package extension.macro.apple;

import haxe.io.Bytes;

typedef ImageInfo =
{
  var width:Int;
  var height:Int;
  var type:String;
  var frames:Int;
}

typedef DecodedImage =
{
  var width:Int;
  var height:Int;
  var pixels:Bytes;
}

@:build(extension.macro.ObjC.build())
@:objc.import('<ImageIO/ImageIO.h>', '<CoreGraphics/CoreGraphics.h>')
@:objc.framework('ImageIO', 'CoreGraphics')
@:objc.code('
static CGImageRef em_images_load(CGImageSourceRef source, int maxSize) CF_RETURNS_RETAINED;

static CGImageRef em_images_load(CGImageSourceRef source, int maxSize)
{
  if (source == NULL) return NULL;
  if (maxSize <= 0) return CGImageSourceCreateImageAtIndex(source, 0, NULL);
  NSDictionary *options = @{
    (__bridge id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
    (__bridge id)kCGImageSourceCreateThumbnailWithTransform: @YES,
    (__bridge id)kCGImageSourceShouldCacheImmediately: @YES,
    (__bridge id)kCGImageSourceThumbnailMaxPixelSize: @(maxSize)
  };
  return CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
}

static NSData *em_images_pixels(CGImageSourceRef source, int maxSize, bool premultiplied)
{
  CGImageRef image = em_images_load(source, maxSize);
  if (image == NULL) return nil;
  size_t width = CGImageGetWidth(image);
  size_t height = CGImageGetHeight(image);
  NSMutableData *data = nil;
  if (width > 0 && height > 0 && width <= 16384 && height <= 16384) data = [NSMutableData dataWithLength:8 + width * height * 4];
  if (data != nil)
  {
    unsigned char *bytes = (unsigned char *)data.mutableBytes;
    int size[2] = { (int)width, (int)height };
    memcpy(bytes, size, sizeof(size));
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(bytes + 8, width, height, 8, width * 4, space, (CGBitmapInfo)kCGImageAlphaPremultipliedLast | (CGBitmapInfo)kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (context == NULL) data = nil;
    else
    {
      CGContextSetBlendMode(context, kCGBlendModeCopy);
      CGContextDrawImage(context, CGRectMake(0, 0, (CGFloat)width, (CGFloat)height), image);
      CGContextRelease(context);
      if (!premultiplied)
      {
        unsigned char *pixel = bytes + 8;
        for (size_t i = 0; i < width * height; i++, pixel += 4)
        {
          unsigned int alpha = pixel[3];
          if (alpha == 0 || alpha == 255) continue;
          for (int channel = 0; channel < 3; channel++) pixel[channel] = (unsigned char)MIN(255u, (pixel[channel] * 255u + alpha / 2) / alpha);
        }
      }
    }
  }
  CGImageRelease(image);
  return data;
}

static CFStringRef em_images_type(NSString *path)
{
  NSString *extension = path.pathExtension.lowercaseString;
  if ([extension isEqualToString:@"jpg"] || [extension isEqualToString:@"jpeg"]) return CFSTR("public.jpeg");
  if ([extension isEqualToString:@"heic"]) return CFSTR("public.heic");
  if ([extension isEqualToString:@"gif"]) return CFSTR("com.compuserve.gif");
  if ([extension isEqualToString:@"tif"] || [extension isEqualToString:@"tiff"]) return CFSTR("public.tiff");
  if ([extension isEqualToString:@"bmp"]) return CFSTR("com.microsoft.bmp");
  return CFSTR("public.png");
}

static bool em_images_write(CGImageRef image, NSString *path, double quality)
{
  if (image == NULL || path.length == 0) return false;
  CGImageDestinationRef target = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], em_images_type(path), 1, NULL);
  if (target == NULL) return false;
  NSDictionary *options = @{(__bridge id)kCGImageDestinationLossyCompressionQuality: @(quality)};
  CGImageDestinationAddImage(target, image, (__bridge CFDictionaryRef)options);
  bool written = CGImageDestinationFinalize(target);
  CFRelease(target);
  return written;
}
')
class Images
{
  @:objc('
  if (path.length == 0) return nil;
  CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
  if (source == NULL) return nil;
  NSDictionary *properties = (__bridge_transfer NSDictionary *)CGImageSourceCopyPropertiesAtIndex(source, 0, NULL);
  NSString *type = (__bridge NSString *)CGImageSourceGetType(source);
  NSDictionary *result = properties == nil ? nil : @{
    @"width": properties[(__bridge id)kCGImagePropertyPixelWidth] ?: @0,
    @"height": properties[(__bridge id)kCGImagePropertyPixelHeight] ?: @0,
    @"type": type ?: @"",
    @"frames": @(CGImageSourceGetCount(source))
  };
  CFRelease(source);
  return result;
  ')
  public static function info(path:String):Null<ImageInfo>;

  public static function load(path:String, maxSize:Int = 0, premultiplied:Bool = true):Null<DecodedImage>
  {
    return unpack(nativeLoad(path, maxSize, premultiplied));
  }

  public static function decode(data:Bytes, maxSize:Int = 0, premultiplied:Bool = true):Null<DecodedImage>
  {
    return unpack(nativeDecode(data, maxSize, premultiplied));
  }

  static function unpack(data:Null<Bytes>):Null<DecodedImage>
  {
    if (data == null || data.length < 8) return null;
    return {width: data.getInt32(0), height: data.getInt32(4), pixels: data.sub(8, data.length - 8)};
  }

  @:objc('
  if (path.length == 0) return nil;
  CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
  NSData *result = em_images_pixels(source, maxSize, premultiplied);
  if (source != NULL) CFRelease(source);
  return result;
  ')
  static function nativeLoad(path:String, maxSize:Int, premultiplied:Bool):Null<Bytes>;

  @:objc('
  if (data.length == 0) return nil;
  CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
  NSData *result = em_images_pixels(source, maxSize, premultiplied);
  if (source != NULL) CFRelease(source);
  return result;
  ')
  static function nativeDecode(data:Bytes, maxSize:Int, premultiplied:Bool):Null<Bytes>;

  public static function convert(source:String, target:String, maxSize:Int = 0, quality:Float = 0.9):Bool
  {
    return nativeConvert(source, target, maxSize, quality);
  }

  @:objc('
  if (source.length == 0) return false;
  CGImageSourceRef input = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:source], NULL);
  if (input == NULL) return false;
  CGImageRef image = em_images_load(input, maxSize);
  CFRelease(input);
  bool written = em_images_write(image, target, quality);
  if (image != NULL) CGImageRelease(image);
  return written;
  ')
  static function nativeConvert(source:String, target:String, maxSize:Int, quality:Float):Bool;

  public static function save(image:DecodedImage, path:String, quality:Float = 0.9, premultiplied:Bool = true):Bool
  {
    if (image.pixels.length < image.width * image.height * 4) return false;
    return nativeSave(image.pixels, image.width, image.height, path, quality, premultiplied);
  }

  @:objc('
  if (width <= 0 || height <= 0) return false;
  CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
  CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGBitmapInfo info = (CGBitmapInfo)(premultiplied ? kCGImageAlphaPremultipliedLast : kCGImageAlphaLast) | (CGBitmapInfo)kCGBitmapByteOrder32Big;
  CGImageRef image = CGImageCreate((size_t)width, (size_t)height, 8, 32, (size_t)width * 4, space, info, provider, NULL, false, kCGRenderingIntentDefault);
  CGColorSpaceRelease(space);
  CGDataProviderRelease(provider);
  bool written = em_images_write(image, path, quality);
  if (image != NULL) CGImageRelease(image);
  return written;
  ')
  static function nativeSave(pixels:Bytes, width:Int, height:Int, path:String, quality:Float, premultiplied:Bool):Bool;
}
