package extension.macro;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.ComplexTypeTools;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

using StringTools;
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

  static final MAIN_META:String = ':objc.main';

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
    cls.meta.add(':cppFileCode', [macro $v{helperCode() + 'extern "C" char *em_poll(void);\n'}], cls.pos);
    return fields;
  }

  public static function build():Array<Field>
  {
    final fields:Array<Field> = Context.getBuildFields();
    final cls = Context.getLocalClass().get();
    final target:Null<String> = platform();
    final generate:Bool = target != null;

    if (generate) Context.getType('extension.macro.internal.Native');

    final symbolPrefix:String = 'em_' + cls.pack.concat([cls.name]).join('_');
    final declarations:Array<String> = [];
    final implementations:Array<String> = [];

    for (field in fields)
    {
      switch (field.kind)
      {
        case FFun(func):
          if (!hasObjCMeta(field.meta)) continue;

          if (field.access == null || !field.access.contains(AStatic))
          {
            Context.error('Objective-C functions must be static', field.pos);
          }

          if (func.ret == null)
          {
            Context.error('Objective-C functions need an explicit return type', field.pos);
          }

          final returnKind:String = kindOf(func.ret, field.pos, true);
          var code:Null<String> = generate ? pickCode(field.meta, target) : null;

          if (code != null && hasMeta(field.meta, MAIN_META))
          {
            if (returnKind != 'Void') Context.error('@:objc.main only works on Void functions', field.pos);
            code = '  em_on_main(^{\n' + code + '\n  });';
          }

          if (code == null)
          {
            if (func.expr == null) func.expr = fallbackBody(returnKind, field.pos);
            continue;
          }

          final symbol:String = symbolPrefix + '_' + field.name;
          final cArgs:Array<String> = [];
          final implArgs:Array<String> = [];
          final callArgs:Array<String> = [];
          final conversions:Array<String> = [];
          final cppArgs:Array<String> = [];
          final haxeArgs:Array<Expr> = [];

          for (i in 0...func.args.length)
          {
            final arg = func.args[i];
            if (arg.type == null) Context.error('Argument "${arg.name}" needs an explicit type', field.pos);
            final kind:String = kindOf(arg.type, field.pos, false);
            cArgs.push(cType(kind, false) + ' ' + arg.name);
            haxeArgs.push(macro $i{arg.name});

            if (kind == 'String')
            {
              implArgs.push('NSString *' + arg.name);
              conversions.push('    NSString *em_ns_' + arg.name + ' = ' + arg.name + ' == NULL ? nil : [NSString stringWithUTF8String:' + arg.name + '];');
              callArgs.push('em_ns_' + arg.name);
              cppArgs.push('em_hx_cstr({' + i + '})');
            }
            else if (kind == 'Json')
            {
              implArgs.push('id ' + arg.name);
              conversions.push('    id em_js_' + arg.name + ' = em_json_parse(' + arg.name + ');');
              callArgs.push('em_js_' + arg.name);
              cppArgs.push('em_hx_cstr({' + i + '})');
              haxeArgs[haxeArgs.length - 1] = macro haxe.Json.stringify($i{arg.name});
            }
            else if (kind == 'Callback' || kind == 'Callback0')
            {
              final withValue:Bool = kind == 'Callback';
              implArgs.push(withValue ? 'void (^' + arg.name + ')(NSString *)' : 'void (^' + arg.name + ')(void)');
              conversions.push('    NSString *em_cbn_' + arg.name + ' = ' + arg.name + ' == NULL ? @"" : [NSString stringWithUTF8String:' + arg.name + '];');
              if (withValue)
                conversions.push('    void (^em_cb_' + arg.name + ')(NSString *) = ^(NSString *value) { if (em_cbn_' + arg.name + '.length > 0) em_emit_ns(em_cbn_' + arg.name + ', value == nil ? @"" : value); };');
              else
                conversions.push('    void (^em_cb_' + arg.name + ')(void) = ^{ if (em_cbn_' + arg.name + '.length > 0) em_emit_ns(em_cbn_' + arg.name + ', @""); };');
              callArgs.push('em_cb_' + arg.name);
              cppArgs.push('em_hx_cstr({' + i + '})');
              haxeArgs[haxeArgs.length - 1] = withValue ? macro extension.macro.Events.callback($i{arg.name}) : macro extension.macro.Events.callback0($i{arg.name});
            }
            else
            {
              implArgs.push(cType(kind, false) + ' ' + arg.name);
              callArgs.push(arg.name);
              cppArgs.push('{' + i + '}');
            }
          }

          final cReturn:String = cType(returnKind, true);
          final implReturn:String = returnKind == 'String' ? 'NSString *' : (returnKind == 'Json' ? 'id ' : cReturn);
          final signature:String = cReturn + ' ' + symbol + '(' + (cArgs.length == 0 ? 'void' : cArgs.join(', ')) + ')';
          final call:String = symbol + '_impl(' + callArgs.join(', ') + ')';

          final body:Array<String> = [];
          body.push('static ' + implReturn + ' ' + symbol + '_impl(' + (implArgs.length == 0 ? 'void' : implArgs.join(', ')) + ')');
          body.push('{');
          body.push(code);
          body.push('}');
          body.push('');
          body.push('extern "C" ' + signature);
          body.push('{');
          body.push('  @autoreleasepool');
          body.push('  {');
          for (line in conversions) body.push(line);
          switch (returnKind)
          {
            case 'Void':
              body.push('    ' + call + ';');
            case 'String':
              body.push('    return em_cstr(' + call + ');');
            case 'Json':
              body.push('    return em_json_string(' + call + ');');
            default:
              body.push('    return ' + call + ';');
          }
          body.push('  }');
          body.push('}');
          implementations.push(body.join('\n'));

          declarations.push('extern "C" ' + signature + ';');

          var cppCall:String = symbol + '(' + cppArgs.join(', ') + ')';
          if (returnKind == 'String' || returnKind == 'Json') cppCall = 'em_hx_take(' + cppCall + ')';
          final callExpr:Expr = {expr: ECall(macro untyped __cpp__, [macro $v{cppCall}].concat(haxeArgs)), pos: field.pos};
          func.expr = switch (returnKind)
          {
            case 'Void': macro $callExpr;
            case 'Json': macro
              {
                final em_raw:Null<String> = $callExpr;
                return em_raw == null || em_raw.length == 0 ? null : haxe.Json.parse(em_raw);
              };
            default: macro return $callExpr;
          };

        default:
          if (hasObjCMeta(field.meta)) Context.error('Only functions can use Objective-C metadata', field.pos);
      }
    }

    if (!generate || implementations.length == 0) return fields;

    final fileName:String = cls.pack.concat([cls.name]).join('_') + '.mm';
    final filePath:String = Path.join([outputPath(), fileName]);
    final source:Array<String> = [];
    source.push('#import "extension_macro.h"');
    for (header in collectStrings(cls.meta.get(), IMPORT_META))
    {
      source.push('#import ' + (header.startsWith('<') || header.startsWith('"') ? header : '<' + header + '>'));
    }
    source.push('');
    for (code in collectStrings(cls.meta.get(), CODE_META))
    {
      source.push(code);
      source.push('');
    }
    source.push(implementations.join('\n\n'));
    source.push('');

    if (!Context.defined('display')) writeIfChanged(filePath, source.join('\n'));

    var xml:String = '<files id="extension-macro">\n  <file name="' + filePath + '"/>\n</files>';
    if (target == 'mac')
    {
      final frameworks:Array<String> = collectStrings(cls.meta.get(), FRAMEWORK_META);
      if (frameworks.length > 0)
      {
        xml += '\n<target id="haxe">';
        for (framework in frameworks)
        {
          xml += '\n  <vflag name="-framework" value="' + framework + '"/>';
        }
        xml += '\n</target>';
      }
    }

    cls.meta.add(':buildXml', [macro $v{xml}], cls.pos);
    cls.meta.add(':cppFileCode', [macro $v{helperCode() + declarations.join('\n') + '\n'}], cls.pos);

    return fields;
  }

  static function helperCode():String
  {
    return '#include <stdlib.h>\n'
      + 'static inline const char *em_hx_cstr(::String value) { return value.raw_ptr() == 0 ? (const char *)0 : value.utf8_str(); }\n'
      + 'static inline ::String em_hx_take(char *value) { if (value == 0) return ::String(); ::String result = ::String::create(value); free(value); return result; }\n';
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

  static function pickCode(meta:Metadata, target:String):Null<String>
  {
    final specific:String = target == 'ios' ? IOS_META : MAC_META;
    var shared:Null<String> = null;
    for (entry in meta)
    {
      if (entry.name == specific) return metaString(entry);
      if (entry.name == SHARED_META) shared = metaString(entry);
    }
    return shared;
  }

  static function metaString(entry:MetadataEntry):String
  {
    if (entry.params == null || entry.params.length == 0) Context.error('@${entry.name} needs Objective-C code', entry.pos);
    return switch (entry.params[0].expr)
    {
      case EConst(CString(value, _)): value;
      default: Context.error('@${entry.name} expects a string', entry.pos);
    }
  }

  static function collectStrings(meta:Metadata, name:String):Array<String>
  {
    final result:Array<String> = [];
    for (entry in meta)
    {
      if (entry.name != name || entry.params == null) continue;
      for (param in entry.params)
      {
        switch (param.expr)
        {
          case EConst(CString(value, _)): result.push(value);
          default: Context.error('@${name} expects strings', entry.pos);
        }
      }
    }
    return result;
  }

  static final CALLBACK:EReg = ~/^\(?(?:[A-Za-z_][A-Za-z0-9_]*:)?(?:StdTypes\.)?String\)?->(?:StdTypes\.)?Void$/;

  static final CALLBACK0:EReg = ~/^(?:\(\)|(?:StdTypes\.)?Void)->(?:StdTypes\.)?Void$/;

  static function kindOf(type:ComplexType, pos:Position, allowVoid:Bool):String
  {
    switch (type)
    {
      case TAnonymous(_): return 'Json';
      case TFunction(_, _) | TNamed(_, TFunction(_, _)):
        if (allowVoid) Context.error('Objective-C functions cannot return callbacks', pos);
      default:
    }

    final name:String = ComplexTypeTools.toString(type);
    final compact:String = name.replace(' ', '');
    if (!allowVoid && CALLBACK.match(compact)) return 'Callback';
    if (!allowVoid && CALLBACK0.match(compact)) return 'Callback0';
    if (compact.startsWith('Array<') || compact.startsWith('Null<Array<') || compact.startsWith('haxe.DynamicAccess<') || compact.startsWith('DynamicAccess<')) return 'Json';

    return switch (name)
    {
      case 'Dynamic' | 'Any' | 'Null<Dynamic>': 'Json';
      case 'Int' | 'StdTypes.Int': 'Int';
      case 'Float' | 'StdTypes.Float': 'Float';
      case 'Bool' | 'StdTypes.Bool': 'Bool';
      case 'String' | 'Null<String>': 'String';
      case 'Void' | 'StdTypes.Void' if (allowVoid): 'Void';
      default: Context.error('Unsupported Objective-C type "$name", use Int, Float, Bool, String, Void, Array, Dynamic, an anonymous structure, String->Void or Void->Void', pos);
    }
  }

  static function cType(kind:String, isReturn:Bool):String
  {
    return switch (kind)
    {
      case 'Int': 'int';
      case 'Float': 'double';
      case 'Bool': 'bool';
      case 'String' | 'Json': isReturn ? 'char *' : 'const char *';
      case 'Callback' | 'Callback0': 'const char *';
      default: 'void';
    }
  }

  static function fallbackBody(kind:String, pos:Position):Expr
  {
    return switch (kind)
    {
      case 'Int': macro return 0;
      case 'Float': macro return 0.0;
      case 'Bool': macro return false;
      case 'String' | 'Json': macro return null;
      default: macro {};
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
