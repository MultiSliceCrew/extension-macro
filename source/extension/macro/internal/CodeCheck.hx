package extension.macro.internal;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

using StringTools;

private typedef OpenBracket =
{
  var character:Int;
  var index:Int;
}

class CodeCheck
{
  static final RETURN:EReg = ~/(^|[^A-Za-z0-9_])return([^A-Za-z0-9_]|$)/;

  public static function run(code:String, pos:Position, needsReturn:Bool):Void
  {
    final problem:Null<{message:String, index:Int}> = find(code);
    if (problem != null) Context.error('Objective-C: ' + problem.message, locate(code, pos, problem.index));
    if (needsReturn && !RETURN.match(code) && code.indexOf('@throw') < 0) Context.error('Objective-C: this function returns a value, but its code has no return', pos);
  }

  public static function find(code:String):Null<{message:String, index:Int}>
  {
    var stack:Array<OpenBracket> = [];
    final branches:Array<{before:Array<OpenBracket>, after:Null<Array<OpenBracket>>, index:Int}> = [];
    final length:Int = code.length;
    var i:Int = 0;
    var lineStart:Bool = true;

    while (i < length)
    {
      final c:Int = code.fastCodeAt(i);

      if (c == '\n'.code)
      {
        lineStart = true;
        i++;
        continue;
      }
      if (c == ' '.code || c == '\t'.code || c == '\r'.code)
      {
        i++;
        continue;
      }

      if (c == '#'.code && lineStart)
      {
        final start:Int = i;
        while (i < length && !(code.fastCodeAt(i) == '\n'.code && code.fastCodeAt(i - 1) != '\\'.code)) i++;
        final directive:String = code.substring(start + 1, i).ltrim();
        if (directive.startsWith('if')) branches.push({before: stack.copy(), after: null, index: start});
        else if (directive.startsWith('el'))
        {
          final branch = branches[branches.length - 1];
          if (branch == null) return {message: '#' + directive.split(' ')[0].trim() + ' without #if', index: start};
          if (branch.after == null) branch.after = stack;
          stack = branch.before.copy();
        }
        else if (directive.startsWith('endif'))
        {
          final branch = branches.pop();
          if (branch == null) return {message: '#endif without #if', index: start};
          if (branch.after != null) stack = branch.after;
        }
        continue;
      }
      lineStart = false;

      if (c == '/'.code && code.fastCodeAt(i + 1) == '/'.code)
      {
        while (i < length && code.fastCodeAt(i) != '\n'.code) i++;
        continue;
      }
      if (c == '/'.code && code.fastCodeAt(i + 1) == '*'.code)
      {
        final end:Int = code.indexOf('*/', i + 2);
        if (end < 0) return {message: 'comment without an end', index: i};
        i = end + 2;
        continue;
      }
      if (c == '"'.code || c == "'".code)
      {
        final start:Int = i;
        i++;
        while (i < length && code.fastCodeAt(i) != c)
        {
          if (code.fastCodeAt(i) == '\n'.code) return {message: 'text without closing quotes', index: start};
          i += code.fastCodeAt(i) == '\\'.code ? 2 : 1;
        }
        if (i >= length) return {message: 'text without closing quotes', index: start};
        i++;
        continue;
      }

      switch (c)
      {
        case '('.code | '['.code | '{'.code: stack.push({character: c, index: i});
        case ')'.code | ']'.code | '}'.code:
          final open:Null<OpenBracket> = stack.pop();
          if (open == null) return {message: '"' + String.fromCharCode(c) + '" was never opened', index: i};
          if (closing(open.character) != c) return {message: '"' + String.fromCharCode(open.character) + '" is closed with "' + String.fromCharCode(c) + '"', index: i};
        default:
      }
      i++;
    }

    if (branches.length > 0) return {message: '#if without #endif', index: branches[branches.length - 1].index};
    if (stack.length > 0)
    {
      final open:OpenBracket = stack[stack.length - 1];
      return {message: '"' + String.fromCharCode(open.character) + '" is never closed', index: open.index};
    }
    return null;
  }

  static function closing(character:Int):Int
  {
    return switch (character)
    {
      case '('.code: ')'.code;
      case '['.code: ']'.code;
      default: '}'.code;
    }
  }

  static function locate(code:String, pos:Position, index:Int):Position
  {
    final info = Context.getPosInfos(pos);
    final bytes:Int = haxe.io.Bytes.ofString(code).length;
    if (info.max - info.min - 2 != bytes) return pos;
    final start:Int = info.min + 1 + haxe.io.Bytes.ofString(code.substr(0, index)).length;
    return Context.makePosition({file: info.file, min: start, max: start + 1});
  }
}
#end
