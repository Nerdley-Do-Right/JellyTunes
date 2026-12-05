#import "JTImageCache.h"
#import "JTJellyfinClient.h"
#import "JTSettings.h"

@interface JTImageCache ()
@property (nonatomic, strong) NSCache *memoryCache;
@property (nonatomic, copy) NSString *diskCacheDir;
@end

@implementation JTImageCache

+ (instancetype)sharedCache {
    static JTImageCache *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTImageCache alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _memoryCache = [[NSCache alloc] init];
        _memoryCache.countLimit = 150;

        NSArray *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
        _diskCacheDir = [[caches objectAtIndex:0] stringByAppendingPathComponent:@"JellyTunesArtwork"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_diskCacheDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
    }
    return self;
}

- (NSString *)cacheKeyForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth {
    return [NSString stringWithFormat:@"%@_%ld", itemId, (long)maxWidth];
}

- (NSString *)diskPathForKey:(NSString *)key {
    NSString *safe = [[key stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
                      stringByReplacingOccurrencesOfString:@":" withString:@"_"];
    return [self.diskCacheDir stringByAppendingPathComponent:[safe stringByAppendingString:@".img"]];
}

- (UIImage *)cachedImageForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth {
    if (![JTSettings sharedSettings].showAlbumArt || itemId.length == 0) {
        return nil;
    }

    NSString *key = [self cacheKeyForItemId:itemId maxWidth:maxWidth];
    UIImage *mem = [self.memoryCache objectForKey:key];
    if (mem) return mem;

    NSString *path = [self diskPathForKey:key];
    if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
        NSData *data = [NSData dataWithContentsOfFile:path];
        UIImage *img = [UIImage imageWithData:data];
        if (img) {
            [self.memoryCache setObject:img forKey:key];
            return img;
        }
    }
    return nil;
}

- (void)loadImageForItemId:(NSString *)itemId
                  maxWidth:(NSInteger)maxWidth
                completion:(void (^)(UIImage *image))completion {
    if (![JTSettings sharedSettings].showAlbumArt || itemId.length == 0) {
        if (completion) completion(nil);
        return;
    }

    UIImage *cached = [self cachedImageForItemId:itemId maxWidth:maxWidth];
    if (cached) {
        if (completion) completion(cached);
        return;
    }

    if ([JTSettings sharedSettings].offlineMode) {
        if (completion) completion(nil);
        return;
    }

    NSURL *url = [[JTJellyfinClient sharedClient] artworkURLForItemId:itemId maxWidth:maxWidth];
    if (!url) {
        if (completion) completion(nil);
        return;
    }

    NSString *key = [self cacheKeyForItemId:itemId maxWidth:maxWidth];
    NSString *diskPath = [self diskPathForKey:key];

    NSURLRequest *req = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
    [[JTJellyfinClient sharedClient] startDataRequest:req completion:^(NSData *data, NSURLResponse *response, NSError *error) {
        UIImage *img = nil;
        if (!error && data.length > 0) {
            img = [UIImage imageWithData:data];
            if (img) {
                [self.memoryCache setObject:img forKey:key];
                [data writeToFile:diskPath atomically:YES];
            }
        }
        if (completion) completion(img);
    }];
}

- (void)clearCache {
    [self.memoryCache removeAllObjects];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.diskCacheDir error:nil];
    for (NSString *file in files) {
        [fm removeItemAtPath:[self.diskCacheDir stringByAppendingPathComponent:file] error:nil];
    }
}

- (NSString *)formattedDiskCacheSize {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.diskCacheDir error:nil];
    unsigned long long totalBytes = 0;
    for (NSString *file in files) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:[self.diskCacheDir stringByAppendingPathComponent:file] error:nil];
        totalBytes += [attrs fileSize];
    }
    double mb = totalBytes / (1024.0 * 1024.0);
    return [NSString stringWithFormat:@"%.1f MB", mb];
}

@end
