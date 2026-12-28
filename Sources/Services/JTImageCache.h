#import <UIKit/UIKit.h>

@interface JTImageCache : NSObject

+ (instancetype)sharedCache;

- (void)loadImageForItemId:(NSString *)itemId
                  maxWidth:(NSInteger)maxWidth
                completion:(void (^)(UIImage *image))completion;

- (UIImage *)cachedImageForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth;

- (void)cacheOfflineArtworkForItemId:(NSString *)itemId;

- (void)clearCache;

- (NSString *)formattedDiskCacheSize;

@end
