#import "DocumentKitSavedFiles.h"

#import "DocumentKitFileUtils.h"

static NSString *const DocumentKitSavedRootPath = @"document-kit/saved";
static NSString *const DocumentKitSavedPartSuffix = @".part";
static const NSInteger DocumentKitSavedMaxNameAttempts = 1000;

@implementation DocumentKitSavedFiles

+ (NSURL *)rootURL
{
  NSURL *applicationSupport = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                                   inDomains:NSUserDomainMask]
                                  .firstObject;
  return [applicationSupport URLByAppendingPathComponent:DocumentKitSavedRootPath isDirectory:YES];
}

+ (nullable NSURL *)saveFileAtURL:(NSURL *)sourceURL
                         fileName:(NSString *)fileName
                           folder:(NSString *)folder
                            error:(NSError **)error
{
  NSFileManager *fileManager = NSFileManager.defaultManager;
  NSURL *directoryURL = [self URLInsideRootFor:[self sanitizedFolder:folder]];
  if (![fileManager createDirectoryAtURL:directoryURL withIntermediateDirectories:YES attributes:nil error:error]) {
    return nil;
  }

  NSString *name = [self sanitizedFileName:fileName.length > 0 ? fileName : sourceURL.lastPathComponent];
  NSURL *targetURL = [self freeFileURLIn:directoryURL name:name];
  if (targetURL == nil) {
    if (error) {
      *error = [DocumentKitFileUtils errorWithMessage:[NSString stringWithFormat:@"No free name for %@", name]];
    }
    return nil;
  }

  // Copied under a temporary name first, so a failed copy never leaves a half file behind.
  NSURL *partURL = [directoryURL URLByAppendingPathComponent:[targetURL.lastPathComponent stringByAppendingString:DocumentKitSavedPartSuffix]];
  [fileManager removeItemAtURL:partURL error:nil];
  if (![fileManager copyItemAtURL:sourceURL toURL:partURL error:error] ||
      ![fileManager moveItemAtURL:partURL toURL:targetURL error:error]) {
    [fileManager removeItemAtURL:partURL error:nil];
    return nil;
  }
  return targetURL;
}

+ (NSString *)relativePathOf:(NSURL *)fileURL
{
  NSString *rootPath = [self rootURL].URLByStandardizingPath.path;
  NSString *filePath = fileURL.URLByStandardizingPath.path;
  NSString *prefix = [rootPath stringByAppendingString:@"/"];
  return [filePath hasPrefix:prefix] ? [filePath substringFromIndex:prefix.length] : fileURL.lastPathComponent;
}

+ (BOOL)deleteFileAtPath:(NSString *)path error:(NSError **)error
{
  NSArray<NSString *> *components = [self pathComponentsOf:path];
  if (components == nil || components.count == 0) {
    if (error) {
      *error = [DocumentKitFileUtils errorWithMessage:@"Not a path inside the saved-files folder"];
    }
    return NO;
  }
  NSURL *fileURL = [self URLInsideRootFor:[components componentsJoinedByString:@"/"]];
  if (![NSFileManager.defaultManager fileExistsAtPath:fileURL.path]) {
    if (error) {
      *error = nil;
    }
    return NO;
  }
  return [NSFileManager.defaultManager removeItemAtURL:fileURL error:error];
}

+ (BOOL)clearFolder:(NSString *)folder error:(NSError **)error
{
  NSURL *directoryURL = [self URLInsideRootFor:[self sanitizedFolder:folder]];
  if (![NSFileManager.defaultManager fileExistsAtPath:directoryURL.path]) {
    return YES;
  }
  return [NSFileManager.defaultManager removeItemAtURL:directoryURL error:error];
}

#pragma mark - Private

/// An empty relativePath is the root itself. relativePath must already be free of "." and "..".
+ (NSURL *)URLInsideRootFor:(NSString *)relativePath
{
  NSURL *rootURL = [self rootURL];
  return relativePath.length > 0 ? [rootURL URLByAppendingPathComponent:relativePath] : rootURL;
}

/// The path's components, or nil when one of them would leave the folder ("..").
+ (nullable NSArray<NSString *> *)pathComponentsOf:(NSString *)path
{
  NSMutableArray<NSString *> *components = [NSMutableArray array];
  for (NSString *component in [path componentsSeparatedByString:@"/"]) {
    if ([component isEqualToString:@".."]) {
      return nil;
    }
    if (component.length > 0 && ![component isEqualToString:@"."]) {
      [components addObject:component];
    }
  }
  return components;
}

+ (NSString *)sanitizedFolder:(NSString *)folder
{
  NSMutableArray<NSString *> *segments = [NSMutableArray array];
  for (NSString *segment in [folder componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/\\"]]) {
    NSString *trimmed = [segment stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (trimmed.length > 0 && ![trimmed isEqualToString:@"."] && ![trimmed isEqualToString:@".."]) {
      [segments addObject:[self sanitizedFileName:trimmed]];
    }
  }
  return [segments componentsJoinedByString:@"/"];
}

/// No spaces or path characters, so the file:// URI needs no escaping.
+ (NSString *)sanitizedFileName:(NSString *)fileName
{
  static NSRegularExpression *unsafeCharacters;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    unsafeCharacters = [NSRegularExpression regularExpressionWithPattern:@"[\\s/\\\\:*?\"<>|]+" options:0 error:nil];
  });
  NSString *trimmed = [fileName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  NSString *cleaned = [unsafeCharacters stringByReplacingMatchesInString:trimmed
                                                                 options:0
                                                                   range:NSMakeRange(0, trimmed.length)
                                                            withTemplate:@"_"];
  while ([cleaned hasPrefix:@"."]) {
    cleaned = [cleaned substringFromIndex:1];
  }
  if (cleaned.length == 0) {
    long long milliseconds = (long long)(NSDate.date.timeIntervalSince1970 * 1000);
    return [NSString stringWithFormat:@"File_%lld", milliseconds];
  }
  return cleaned;
}

/// name, or name-2.ext, name-3.ext… when it is taken. nil when every attempt is taken.
+ (nullable NSURL *)freeFileURLIn:(NSURL *)directoryURL name:(NSString *)name
{
  NSFileManager *fileManager = NSFileManager.defaultManager;
  NSURL *candidateURL = [directoryURL URLByAppendingPathComponent:name];
  if (![fileManager fileExistsAtPath:candidateURL.path]) {
    return candidateURL;
  }
  NSString *baseName = name.stringByDeletingPathExtension;
  NSString *extension = name.pathExtension;
  for (NSInteger number = 2; number <= DocumentKitSavedMaxNameAttempts; number++) {
    NSString *numberedName = [NSString stringWithFormat:@"%@-%ld", baseName, (long)number];
    if (extension.length > 0) {
      numberedName = [numberedName stringByAppendingPathExtension:extension];
    }
    NSURL *numberedURL = [directoryURL URLByAppendingPathComponent:numberedName];
    if (![fileManager fileExistsAtPath:numberedURL.path]) {
      return numberedURL;
    }
  }
  return nil;
}

@end
