package extension.macro;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import extension.macro.internal.CodeCheck;
import extension.macro.internal.NativeType;
import sys.FileSystem;
import sys.io.File;

using StringTools;

private typedef CodePart =
{
  var code:String;
  var pos:Position;
}
#end

class ObjC
{
  #if macro
  static final SHARED_META:String = ':objc';

  static final IOS_META:String = ':objc.ios';

  static final MAC_META:String = ':objc.mac';

  static final IMPORT_META:String = ':objc.import';

  static final CODE_META:String = ':objc.code';

  static final FRAMEWORK_META:String = ':objc.framework';

  static final IOS_FRAMEWORK_META:String = ':objc.framework.ios';

  static final MAC_FRAMEWORK_META:String = ':objc.framework.mac';

  static final LIBRARY_META:String = ':objc.library';

  static final MAIN_META:String = ':objc.main';

  static final ASYNC_META:String = ':objc.async';

  static final BACKGROUND_META:String = ':objc.background';

  static final AVAILABLE_META:String = ':objc.available';

  public static function platform():Null<String>
  {
    if (!Context.defined('cpp')) return null;
    if (Context.defined('ios')) return 'ios';
    if (Context.defined('mac') || Context.defined('macos')) return 'mac';
    return null;
  }

  public static function active():Bool
  {
    return platform() != null;
  }

  public static function projectPath():String
  {
    final classFile:String = Context.resolvePath('extension/macro/ObjC.hx');
    return Path.normalize(Path.join([FileSystem.absolutePath(Path.directory(classFile)), '..', '..', '..', 'project']));
  }

  public static function outputPath():String
  {
    final output:String = Compiler.getOutput();
    final base:String = output == null || output.length == 0 ? 'bin' : output;
    return Path.normalize(Path.join([FileSystem.absolutePath(base), 'extension-macro']));
  }

  public static function setup():Array<Field>
  {
    final fields:Array<Field> = Context.getBuildFields();
    if (!active()) return fields;

    final project:String = projectPath();
    final cls = Context.getLocalClass().get();
    cls.meta.add(':buildXml', [
      macro $v{'<files id="extension-macro">\n'
        + '  <compilerflag value="-fobjc-arc"/>\n'
        + '  <compilerflag value="-I' + Path.join([project, 'include']) + '"/>\n'
        + '  <file name="' + Path.join([project, 'src', 'ExtensionMacro.mm']) + '"/>\n'
        + '</files>\n'
        + '<target id="haxe">\n'
        + '  <files id="extension-macro"/>\n'
        + '</target>'}
    ], cls.pos);
    cls.meta.add(':cppFileCode', [macro $v{helperCode() + 'extern "C" char *em_poll(void);\nextern "C" int em_pending(void);\nextern "C" void em_object_release(int handle);\nextern "C" char *em_object_describe(int handle);\nextern "C" int em_object_count(void);\n'}], cls.pos);
    return fields;
  }

  public static function build():Array<Field>
  {
    final fields:Array<Field> = Context.getBuildFields();
    final cls = Context.getLocalClass().get();
    final classMeta:Metadata = cls.meta.get();
    final target:Null<String> = platform();
    final generate:Bool = target != null;

    if (generate) Context.getType('extension.macro.internal.Native');

    for (part in collectCode(classMeta, CODE_META)) CodeCheck.run(part.code, part.pos, false);

    final symbolPrefix:String = 'em_' + cls.pack.concat([cls.name]).join('_');
    final className:String = cls.pack.concat([cls.name]).join('.');
    final declarations:Array<String> = [];
    final implementations:Array<String> = [];

    for (field in fields)
    {
      switch (field.kind)
      {
        case FFun(func):
          if (!hasObjCMeta(field.meta)) continue;

          if (field.access == null || !field.access.contains(AStatic)) Context.error('Objective-C functions must be static', field.pos);
          if (func.ret == null) Context.error('Objective-C functions need an explicit return type', field.pos);

          final returnType:NativeType = NativeTypes.fromComplex(func.ret, field.pos);
          if (returnType.match(TCallback(_))) Context.error('Objective-C functions cannot return callbacks', field.pos);

          final deferred:Bool = hasMeta(field.meta, MAIN_META) || hasMeta(field.meta, ASYNC_META) || hasMeta(field.meta, BACKGROUND_META);
          if (deferred && returnType != TVoid) Context.error('@:objc.main, @:objc.async and @:objc.background only work on Void functions', field.pos);

          for (entry in field.meta)
          {
            if (entry.name != SHARED_META && entry.name != IOS_META && entry.name != MAC_META) continue;
            final part:CodePart = metaCode(entry);
            CodeCheck.run(part.code, part.pos, returnType != TVoid);
          }

          final part:Null<CodePart> = generate ? pickCode(field.meta, target) : null;
          if (part == null)
          {
            for (arg in func.args)
              if (arg.type != null) NativeTypes.fromComplex(arg.type, field.pos);
            if (func.expr == null) func.expr = fallbackBody(returnType);
            continue;
          }

          final available:Array<String> = collectStrings(field.meta, AVAILABLE_META).concat(collectStrings(classMeta, AVAILABLE_META));
          final code:String = wrapCode(part, field.meta, available, returnType, target, cls.name);

          final symbol:String = symbolPrefix + '_' + field.name;
          final cArgs:Array<String> = [];
          final implArgs:Array<String> = [];
          final callArgs:Array<String> = [];
          final conversions:Array<String> = [];
          final cppArgs:Array<String> = [];
          final haxeArgs:Array<Expr> = [];
          final prepare:Array<Expr> = [];

          for (i in 0...func.args.length)
          {
            final arg = func.args[i];
            if (arg.type == null) Context.error('Argument "${arg.name}" needs an explicit type', field.pos);
            final type:NativeType = NativeTypes.fromComplex(arg.type, field.pos);
            final name:String = arg.name;
            final value:Expr = macro $i{name};
            implArgs.push(NativeTypes.declare(type, name));

            switch (type)
            {
              case TVoid:
                Context.error('Argument "$name" cannot be Void', field.pos);

              case TInt | TFloat | TBool:
                cArgs.push(cType(type) + ' ' + name);
                callArgs.push(name);
                cppArgs.push('{$i}');
                haxeArgs.push(primitive(type, value));

              case TString:
                cArgs.push('const char *' + name);
                conversions.push('NSString *em_ns_$name = $name == NULL ? nil : [NSString stringWithUTF8String:$name];');
                callArgs.push('em_ns_' + name);
                cppArgs.push('em_hx_cstr({$i})');
                haxeArgs.push(primitive(type, value));

              case TNumber | TList | TStructure | TJson:
                cArgs.push('const char *' + name);
                conversions.push('id em_js_$name = em_json_parse($name);');
                callArgs.push('em_js_' + name);
                cppArgs.push('em_hx_cstr({$i})');
                haxeArgs.push(hold('em_text_' + name, macro :Null<String>, macro haxe.Json.stringify($value), prepare, field.pos));

              case TObject:
                cArgs.push('int ' + name);
                callArgs.push('em_object($name)');
                cppArgs.push('{$i}');
                haxeArgs.push(primitive(TInt, value));

              case TBytes:
                cArgs.push('const unsigned char *$name, int ${name}_length');
                conversions.push('NSData *em_bytes_$name = $name == NULL ? nil : [NSData dataWithBytes:$name length:(NSUInteger)${name}_length];');
                callArgs.push('em_bytes_' + name);
                cppArgs.push('em_hx_bytes({$i}), em_hx_bytes_length({$i})');
                haxeArgs.push(hold('em_data_' + name, macro :Null<haxe.io.BytesData>, macro $value == null ? null : $value.getData(), prepare, field.pos));

              case TCallback(argument):
                cArgs.push('const char *' + name);
                conversions.push('NSString *em_cbn_$name = $name == NULL ? @"" : [NSString stringWithUTF8String:$name];');
                conversions.push(callbackBlock(name, argument));
                callArgs.push('em_cb_' + name);
                cppArgs.push('em_hx_cstr({$i})');
                haxeArgs.push(hold('em_name_' + name, macro :String, callbackExpr(value, argument), prepare, field.pos));
            }
          }

          final cReturn:String = cType(returnType);
          final signature:String = cReturn + (cReturn.endsWith('*') ? '' : ' ') + symbol + '(' + (cArgs.length == 0 ? 'void' : cArgs.join(', ')) + ')';
          final call:String = symbol + '_impl(' + callArgs.join(', ') + ')';
          final implReturn:String = returnType == TObject || NativeTypes.isJson(returnType) ? 'id ' : NativeTypes.objcType(returnType);

          final body:Array<String> = [];
          body.push('static ' + implReturn + (implReturn.endsWith('*') || implReturn.endsWith(' ') ? '' : ' ') + symbol + '_impl(' + (implArgs.length == 0 ? 'void' : implArgs.join(', ')) + ')');
          body.push('{');
          body.push(code);
          body.push('}');
          body.push('');
          body.push('extern "C" ' + signature);
          body.push('{');
          body.push('  @autoreleasepool');
          body.push('  {');
          body.push('    @try');
          body.push('    {');
          for (line in conversions) body.push('      ' + line);
          body.push('      ' + switch (returnType)
          {
            case TVoid: call + ';';
            case TString: 'return em_cstr(' + call + ');';
            case TObject: 'return em_object_keep(' + call + ');';
            case TBytes: 'return em_bytes(' + call + ');';
            case type if (NativeTypes.isJson(type)): 'return em_json_string(' + call + ');';
            default: 'return ' + call + ';';
          });
          body.push('    }');
          body.push('    @catch (NSException *em_error)');
          body.push('    {');
          body.push('      em_report_exception(@"' + className + '.' + field.name + '", em_error);');
          if (returnType != TVoid) body.push('      return ' + (cReturn.endsWith('*') ? 'NULL' : NativeTypes.defaultValue(returnType == TObject ? TInt : returnType)) + ';');
          body.push('    }');
          body.push('  }');
          body.push('}');
          implementations.push(body.join('\n'));
          declarations.push('extern "C" ' + signature + ';');

          func.expr = callBody(symbol, returnType, cppArgs, haxeArgs, prepare, field.pos);

        default:
          if (hasObjCMeta(field.meta)) Context.error('Only functions can use Objective-C metadata', field.pos);
      }
    }

    if (!generate || implementations.length == 0) return fields;

    final frameworks:Array<String> = collectStrings(classMeta, FRAMEWORK_META).concat(collectStrings(classMeta, target == 'ios' ? IOS_FRAMEWORK_META : MAC_FRAMEWORK_META));
    final libraries:Array<String> = collectStrings(classMeta, LIBRARY_META);
    final fileName:String = cls.pack.concat([cls.name]).join('_') + '.mm';
    final filePath:String = Path.join([outputPath(), fileName]);
    final source:Array<String> = [];
    source.push('#import "extension_macro.h"');
    for (header in collectStrings(classMeta, IMPORT_META))
    {
      source.push('#import ' + (header.startsWith('<') || header.startsWith('"') ? header : '<' + header + '>'));
    }
    source.push('');
    if (target == 'ios')
    {
      for (framework in frameworks) source.push('__asm__(".linker_option \\"-framework\\", \\"$framework\\"");');
      for (library in libraries) source.push('__asm__(".linker_option \\"-l$library\\"");');
    }
    for (part in collectCode(classMeta, CODE_META))
    {
      source.push(mapped(part, cls.name));
      source.push('');
    }
    source.push(implementations.join('\n\n'));
    source.push('');

    if (!Context.defined('display')) writeIfChanged(filePath, source.join('\n'));

    var xml:String = '<files id="extension-macro">\n  <file name="' + filePath + '"/>\n</files>';
    if (target == 'mac' && frameworks.length + libraries.length > 0)
    {
      xml += '\n<target id="haxe">';
      for (framework in frameworks) xml += '\n  <vflag name="-framework" value="' + framework + '"/>';
      for (library in libraries) xml += '\n  <lib name="-l' + library + '"/>';
      xml += '\n</target>';
    }

    cls.meta.add(':buildXml', [macro $v{xml}], cls.pos);
    cls.meta.add(':cppFileCode', [macro $v{helperCode() + declarations.join('\n') + '\n'}], cls.pos);

    return fields;
  }

  static function wrapCode(part:CodePart, meta:Metadata, available:Array<String>, returnType:NativeType, target:String, className:String):String
  {
    var code:String = mapped(part, className);
    if (available.length > 0)
    {
      code = '  if (@available(' + available.join(', ') + ', *))\n  {\n' + code + '\n  }';
      if (returnType != TVoid) code += '\n  return ' + NativeTypes.defaultValue(returnType) + ';';
    }
    if (hasMeta(meta, MAIN_META)) return '  em_on_main(^{\n' + code + '\n  });';
    if (hasMeta(meta, ASYNC_META)) return '  em_async_main(^{\n' + code + '\n  });';
    if (hasMeta(meta, BACKGROUND_META)) return '  em_background(^{\n' + code + '\n  });';
    return code;
  }

  static function mapped(part:CodePart, className:String):String
  {
    if (Context.defined('extension_macro_no_lines')) return part.code;
    final location = haxe.macro.PositionTools.toLocation(part.pos);
    final file:String = location.file.toString().replace('\\', '/').replace('"', '');
    return '#line ' + location.range.start.line + ' "' + file + '"\n' + part.code + '\n#line 1 "' + className + '.generated.mm"';
  }

  static function primitive(type:NativeType, value:Expr):Expr
  {
    return switch (type)
    {
      case TInt: macro (cast $value : Int);
      case TFloat: macro (cast $value : Float);
      case TBool: macro (cast $value : Bool);
      default: macro (cast $value : Null<String>);
    }
  }

  static function callbackBlock(name:String, argument:Null<NativeType>):String
  {
    final guard:String = 'if (em_cbn_$name.length > 0) ';
    if (argument == null) return 'void (^em_cb_$name)(void) = ^{ ${guard}em_emit_ns(em_cbn_$name, @""); };';
    final text:String = switch (argument)
    {
      case TInt: '[NSString stringWithFormat:@"%d", value]';
      case TFloat: '[NSString stringWithFormat:@"%.17g", value]';
      case TBool: 'value ? @"1" : @"0"';
      case TString: 'value == nil ? @"" : value';
      case TObject: '[NSString stringWithFormat:@"%d", em_object_keep(value)]';
      default: 'em_json_ns(value)';
    }
    return NativeTypes.declare(TCallback(argument), 'em_cb_' + name) + ' = ^(' + NativeTypes.declare(argument, 'value') + ') { ' + guard + 'em_emit_ns(em_cbn_$name, $text); };';
  }

  static function callbackExpr(value:Expr, argument:Null<NativeType>):Expr
  {
    if (argument == null) return macro extension.macro.Events.callback0($value);
    return switch (argument)
    {
      case TString: macro extension.macro.Events.callback(cast $value);
      case TInt | TObject: macro extension.macro.Events.callbackInt(cast $value);
      case TFloat: macro extension.macro.Events.callbackFloat(cast $value);
      case TBool: macro extension.macro.Events.callbackBool(cast $value);
      default: macro extension.macro.Events.callbackJson(cast $value);
    }
  }

  static function hold(name:String, type:ComplexType, value:Expr, prepare:Array<Expr>, pos:Position):Expr
  {
    prepare.push({expr: EVars([{name: name, type: type, expr: value}]), pos: pos});
    return macro $i{name};
  }

  static function callBody(symbol:String, returnType:NativeType, cppArgs:Array<String>, haxeArgs:Array<Expr>, prepare:Array<Expr>, pos:Position):Expr
  {
    var cppCall:String = symbol + '(' + cppArgs.join(', ') + ')';
    if (returnType == TString || NativeTypes.isJson(returnType)) cppCall = 'em_hx_take(' + cppCall + ')';
    else if (returnType == TBytes) cppCall = 'em_hx_take_bytes(' + cppCall + ')';
    final call:Expr = {expr: ECall(macro untyped __cpp__, [macro $v{cppCall}].concat(haxeArgs)), pos: pos};
    final result:Expr = switch (returnType)
    {
      case TVoid: call;
      case TInt | TObject: macro
        {
          final em_result:Int = $call;
          return cast em_result;
        };
      case TFloat: macro
        {
          final em_result:Float = $call;
          return cast em_result;
        };
      case TBool: macro
        {
          final em_result:Bool = $call;
          return cast em_result;
        };
      case TBytes: macro
        {
          final em_result:Null<haxe.io.BytesData> = $call;
          return em_result == null ? null : haxe.io.Bytes.ofData(em_result);
        };
      case TString: macro
        {
          final em_result:Null<String> = $call;
          return cast em_result;
        };
      default: macro
        {
          final em_result:Null<String> = $call;
          return em_result == null || em_result.length == 0 ? null : cast haxe.Json.parse(em_result);
        };
    };
    return prepare.length == 0 ? result : macro $b{prepare.concat([result])};
  }

  static function helperCode():String
  {
    return '#include <stdlib.h>\n#include <string.h>\n'
      + 'static inline const char *em_hx_cstr(::String value) { return value.raw_ptr() == 0 ? (const char *)0 : value.utf8_str(); }\n'
      + 'static inline ::String em_hx_take(char *value) { if (value == 0) return ::String(); ::String result = ::String::create(value); free(value); return result; }\n'
      + 'static inline const unsigned char *em_hx_bytes(const ::Array<unsigned char> &value) { if (value.mPtr == 0) return 0; return value->length == 0 ? (const unsigned char *)"" : (const unsigned char *)value->GetBase(); }\n'
      + 'static inline int em_hx_bytes_length(const ::Array<unsigned char> &value) { return value.mPtr == 0 ? 0 : (int)value->length; }\n'
      + 'static inline ::Array<unsigned char> em_hx_take_bytes(char *value) { if (value == 0) return ::Array<unsigned char>(); int length = 0; memcpy(&length, value, sizeof(length)); ::Array<unsigned char> result = ::Array_obj<unsigned char>::__new(length, length); if (length > 0) memcpy(result->GetBase(), value + 8, length); free(value); return result; }\n';
  }

  static function hasMeta(meta:Null<Metadata>, name:String):Bool
  {
    if (meta == null) return false;
    for (entry in meta)
    {
      if (entry.name == name) return true;
    }
    return false;
  }

  static function hasObjCMeta(meta:Null<Metadata>):Bool
  {
    if (meta == null) return false;
    for (entry in meta)
    {
      if (entry.name == SHARED_META || entry.name == IOS_META || entry.name == MAC_META) return true;
    }
    return false;
  }

  static function pickCode(meta:Metadata, target:String):Null<CodePart>
  {
    final specific:String = target == 'ios' ? IOS_META : MAC_META;
    var shared:Null<CodePart> = null;
    for (entry in meta)
    {
      if (entry.name == specific) return metaCode(entry);
      if (entry.name == SHARED_META) shared = metaCode(entry);
    }
    return shared;
  }

  static function metaCode(entry:MetadataEntry):CodePart
  {
    if (entry.params == null || entry.params.length == 0) Context.error('@${entry.name} needs Objective-C code', entry.pos);
    return partOf(entry.name, entry.params[0]);
  }

  static function partOf(name:String, param:Expr):CodePart
  {
    return switch (param.expr)
    {
      case EConst(CString(value, _)): {code: value, pos: param.pos};
      default: Context.error('@$name expects a string', param.pos);
    }
  }

  static function collectCode(meta:Metadata, name:String):Array<CodePart>
  {
    final result:Array<CodePart> = [];
    for (entry in meta)
    {
      if (entry.name != name || entry.params == null) continue;
      for (param in entry.params) result.push(partOf(name, param));
    }
    return result;
  }

  static function collectStrings(meta:Metadata, name:String):Array<String>
  {
    return [for (part in collectCode(meta, name)) part.code];
  }

  static function cType(type:NativeType):String
  {
    return switch (type)
    {
      case TInt | TObject: 'int';
      case TFloat: 'double';
      case TBool: 'bool';
      case TVoid: 'void';
      default: 'char *';
    }
  }

  static function fallbackBody(type:NativeType):Expr
  {
    return switch (type)
    {
      case TInt | TObject: macro return cast 0;
      case TFloat: macro return cast 0.0;
      case TBool: macro return cast false;
      case TVoid: macro {};
      default: macro return null;
    }
  }

  static function writeIfChanged(path:String, content:String):Void
  {
    if (FileSystem.exists(path) && File.getContent(path) == content) return;
    final directory:String = Path.directory(path);
    if (!FileSystem.exists(directory)) FileSystem.createDirectory(directory);
    File.saveContent(path, content);
  }
  #end
}
