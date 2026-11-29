package extension.macro;

class Platform
{
  public static inline final isIOS:Bool = #if (cpp && ios) true #else false #end;

  public static inline final isMac:Bool = #if (cpp && (mac || macos) && !ios) true #else false #end;

  public static inline final isApple:Bool = isIOS || isMac;
}
