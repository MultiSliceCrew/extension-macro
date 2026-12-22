package extension.macro.internal;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;

using StringTools;

enum NativeType
{
  TVoid;
  TInt;
  TFloat;
  TBool;
  TString;
  TNumber;
  TList;
  TStructure;
  TJson;
  TBytes;
  TObject;
  TCallback(argument:Null<NativeType>);
}

class NativeTypes
{
  static final OBJECT_TYPE:String = 'extension.macro.ObjCObject';

  public static function fromComplex(type:ComplexType, pos:Position):NativeType
  {
    return switch (type)
    {
      case TAnonymous(_) | TExtend(_, _): TStructure;
      case TParent(inner) | TOptional(inner) | TNamed(_, inner): fromComplex(inner, pos);
      case TFunction(args, ret):
        if (!isVoid(ret)) Context.error('Objective-C callbacks must return Void', pos);
        final list:Array<ComplexType> = args.filter(arg -> !isVoid(arg));
        if (list.length > 1) Context.error('Objective-C callbacks take one argument at most, use a structure for more', pos);
        TCallback(list.length == 0 ? null : callbackArgument(fromComplex(list[0], pos), pos));
      case TPath(path) if (path.name == 'Null' && path.params != null && path.params.length == 1):
        switch (path.params[0])
        {
          case TPType(inner): nullable(fromComplex(inner, pos));
          default: unsupported('Null', pos);
        }
      case TPath(path) if (path.pack.length == 0 && path.sub == null):
        switch (path.name)
        {
          case 'Void': TVoid;
          case 'Int': TInt;
          case 'Float': TFloat;
          case 'Bool': TBool;
          case 'String': TString;
          case 'Array': TList;
          case 'Dynamic' | 'Any': TJson;
          default: fromType(Context.resolveType(type, pos), pos);
        }
      default: fromType(Context.resolveType(type, pos), pos);
    }
  }

  static function fromType(type:Type, pos:Position):NativeType
  {
    return switch (type)
    {
      case TLazy(load): fromType(load(), pos);
      case TMono(ref): ref.get() == null ? unsupported('Unknown', pos) : fromType(ref.get(), pos);
      case TDynamic(_): TJson;
      case TAnonymous(_): TStructure;
      case TType(ref, params): fromType(Context.follow(type, true), pos);
      case TFun(args, ret):
        if (args.length > 1) Context.error('Objective-C callbacks take one argument at most, use a structure for more', pos);
        TCallback(args.length == 0 ? null : callbackArgument(fromType(args[0].t, pos), pos));
      case TInst(ref, _):
        final cls:ClassType = ref.get();
        switch (cls.pack.concat([cls.name]).join('.'))
        {
          case 'String': TString;
          case 'Array': TList;
          case 'haxe.io.Bytes': TBytes;
          default: unsupported(cls.pack.concat([cls.name]).join('.'), pos);
        }
      case TAbstract(ref, params):
        final abs:AbstractType = ref.get();
        switch (abs.pack.concat([abs.name]).join('.'))
        {
          case 'Void': TVoid;
          case 'Int': TInt;
          case 'Float' | 'Single': TFloat;
          case 'Bool': TBool;
          case 'Any': TJson;
          case 'haxe.DynamicAccess': TStructure;
          case 'Null': nullable(fromType(params[0], pos));
          case name if (name == OBJECT_TYPE): TObject;
          case name:
            if (abs.meta.has(':coreType')) unsupported(name, pos);
            else fromType(abs.type, pos);
        }
      default: unsupported(Std.string(type), pos);
    }
  }

  static function isVoid(type:ComplexType):Bool
  {
    return switch (type)
    {
      case TPath({name: 'Void', pack: []}) | TPath({name: 'StdTypes', sub: 'Void', pack: []}): true;
      case TParent(inner): isVoid(inner);
      default: false;
    }
  }

  static function nullable(type:NativeType):NativeType
  {
    return switch (type)
    {
      case TInt | TFloat | TBool: TNumber;
      default: type;
    }
  }

  static function callbackArgument(type:NativeType, pos:Position):NativeType
  {
    return switch (type)
    {
      case TVoid | TBytes | TCallback(_): Context.error('Objective-C callbacks take Int, Float, Bool, String, Array, Dynamic, a structure or an ObjCObject', pos);
      default: type;
    }
  }

  static function unsupported(name:String, pos:Position):NativeType
  {
    return Context.error('Unsupported Objective-C type "$name", use Int, Float, Bool, String, Void, Array, Dynamic, a structure, haxe.io.Bytes, ObjCObject, an enum abstract over one of them, or a callback such as String->Void', pos);
  }

  public static function isJson(type:NativeType):Bool
  {
    return switch (type)
    {
      case TNumber | TList | TStructure | TJson: true;
      default: false;
    }
  }

  public static function objcType(type:NativeType):String
  {
    return switch (type)
    {
      case TVoid: 'void';
      case TInt: 'int';
      case TFloat: 'double';
      case TBool: 'bool';
      case TString: 'NSString *';
      case TNumber: 'NSNumber *';
      case TList: 'NSArray *';
      case TStructure: 'NSDictionary *';
      case TJson | TObject: 'id ';
      case TBytes: 'NSData *';
      case TCallback(argument): 'void (^)(' + (argument == null ? 'void' : objcType(argument).trim()) + ')';
    }
  }

  public static function declare(type:NativeType, name:String):String
  {
    return switch (type)
    {
      case TCallback(argument): 'void (^' + name + ')(' + (argument == null ? 'void' : objcType(argument).trim()) + ')';
      default:
        final text:String = objcType(type);
        text.endsWith('*') || text.endsWith(' ') ? text + name : text + ' ' + name;
    }
  }

  public static function defaultValue(type:NativeType):String
  {
    return switch (type)
    {
      case TVoid: '';
      case TInt | TFloat: '0';
      case TBool: 'false';
      default: 'nil';
    }
  }
}
#end
