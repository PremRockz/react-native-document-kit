#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Application Support/document-kit/saved/<folder>/<file name>
///
/// Files the app keeps for good (note photos, attachments), unlike everything
/// else DocumentKit writes, which lives in Caches and can be cleared by iOS.
/// Callers address files by their path relative to this folder, because the
/// app's container moves with every app update.
@interface DocumentKitSavedFiles : NSObject

/// The saved-files folder. It may not exist yet.
+ (NSURL *)rootURL;
/// Copies sourceURL into folder. An empty fileName keeps the source's name;
/// a taken name gets a "-2", "-3"… suffix.
+ (nullable NSURL *)saveFileAtURL:(NSURL *)sourceURL
                         fileName:(NSString *)fileName
                           folder:(NSString *)folder
                            error:(NSError **)error;
/// fileURL relative to rootURL, e.g. "notes/Image_1700000000000.jpg".
+ (NSString *)relativePathOf:(NSURL *)fileURL;
/// NO without an error when there was nothing at path.
+ (BOOL)deleteFileAtPath:(NSString *)path error:(NSError **)error;
/// An empty folder clears every saved file.
+ (BOOL)clearFolder:(NSString *)folder error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
