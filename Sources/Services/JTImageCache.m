#import "JTImageCache.h"
#import "JTJellyfinClient.h"
#import "JTSettings.h"

@interface JTImageCache ()
@property (nonatomic, strong) NSCache *memoryCache;
@property (nonatomic, copy) NSString *diskCacheDir;
@property (nonatomic, copy) NSString *offlineArtworkDir;
@property (nonatomic, strong) dispatch_queue_t decodeQueue;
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
        _memoryCache.countLimit = 250;
        _decodeQueue = dispatch_queue_create("com.nerdleydoright.evertunes.imagecache", DISPATCH_QUEUE_CONCURRENT);

        NSArray *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
        _diskCacheDir = [[caches objectAtIndex:0] stringByAppendingPathComponent:@"JellyTunesArtwork"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_diskCacheDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];

        NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        _offlineArtworkDir = [[[docs objectAtIndex:0] stringByAppendingPathComponent:@"Downloads"] stringByAppendingPathComponent:@"Artwork"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_offlineArtworkDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
    }
    return self;
}

- (NSString *)cacheKeyForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth {
    return [NSString stringWithFormat:@"%@_%ld", itemId, (long)maxWidth];
}

- (NSString *)safeFilenameForKey:(NSString *)key {
    NSString *safe = [[key stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
                      stringByReplacingOccurrencesOfString:@":" withString:@"_"];
    return [safe stringByAppendingString:@".img"];
}

- (NSString *)diskPathForKey:(NSString *)key {
    return [self.diskCacheDir stringByAppendingPathComponent:[self safeFilenameForKey:key]];
}

- (NSString *)offlinePathForKey:(NSString *)key {
    return [self.offlineArtworkDir stringByAppendingPathComponent:[self safeFilenameForKey:key]];
}

- (UIImage *)cachedImageForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth {
    if (![JTSettings sharedSettings].showAlbumArt || itemId.length == 0) {
        return nil;
    }
    NSString *key = [self cacheKeyForItemId:itemId maxWidth:maxWidth];
    return [self.memoryCache objectForKey:key];
}

- (void)loadImageForItemId:(NSString *)itemId
                  maxWidth:(NSInteger)maxWidth
                completion:(void (^)(UIImage *image))completion {
    if (![JTSettings sharedSettings].showAlbumArt || itemId.length == 0) {
        if (completion) completion(nil);
        return;
    }

    NSString *key = [self cacheKeyForItemId:itemId maxWidth:maxWidth];
    UIImage *mem = [self.memoryCache objectForKey:key];
    if (mem) {
        if (completion) completion(mem);
        return;
    }

    NSString *offlinePath = [self offlinePathForKey:key];
    NSString *diskPath = [self diskPathForKey:key];
    __weak typeof(self) weakSelf = self;

    dispatch_async(self.decodeQueue, ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSData *data = nil;
        if ([fm fileExistsAtPath:offlinePath]) {
            data = [NSData dataWithContentsOfFile:offlinePath];
        } else if ([fm fileExistsAtPath:diskPath]) {
            data = [NSData dataWithContentsOfFile:diskPath];
        }

        if (data.length > 0) {
            UIImage *img = [UIImage imageWithData:data];
            if (img) {
                [weakSelf.memoryCache setObject:img forKey:key];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (completion) completion(img);
                });
                return;
            }
        }

        if ([JTSettings sharedSettings].offlineMode) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil);
            });
            return;
        }

        NSURL *url = [[JTJellyfinClient sharedClient] artworkURLForItemId:itemId maxWidth:maxWidth];
        if (!url) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil);
            });
            return;
        }

        NSURLRequest *req = [NSURLRequest requestWithURL:url
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:20.0];
        [[JTJellyfinClient sharedClient] startDataRequest:req completion:^(NSData *netData, NSURLResponse *response, NSError *error) {
            if (error || netData.length == 0) {
                if (completion) completion(nil);
                return;
            }
            dispatch_async(weakSelf.decodeQueue, ^{
                UIImage *img = [UIImage imageWithData:netData];
                if (img) {
                    [weakSelf.memoryCache setObject:img forKey:key];
                    [netData writeToFile:diskPath atomically:YES];
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (completion) completion(img);
                });
            });
        }];
    });
}

- (void)cacheOfflineArtworkForItemId:(NSString *)itemId {
    if (itemId.length == 0) return;
    NSArray *widths = @[@(100), @(500)];
    for (NSNumber *wNum in widths) {
        NSInteger w = [wNum integerValue];
        NSString *key = [self cacheKeyForItemId:itemId maxWidth:w];
        NSString *offlinePath = [self offlinePathForKey:key];
        if ([[NSFileManager defaultManager] fileExistsAtPath:offlinePath]) {
            continue;
        }

        NSString *diskPath = [self diskPathForKey:key];
        if ([[NSFileManager defaultManager] fileExistsAtPath:diskPath]) {
            NSData *existing = [NSData dataWithContentsOfFile:diskPath];
            if (existing.length > 0) {
                [existing writeToFile:offlinePath atomically:YES];
                continue;
            }
        }

        NSURL *url = [[JTJellyfinClient sharedClient] artworkURLForItemId:itemId maxWidth:w];
        if (!url) continue;
        NSURLRequest *req = [NSURLRequest requestWithURL:url
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:20.0];
        __weak typeof(self) weakSelf = self;
        [[JTJellyfinClient sharedClient] startDataRequest:req completion:^(NSData *data, NSURLResponse *response, NSError *error) {
            if (!error && data.length > 0) {
                dispatch_async(weakSelf.decodeQueue, ^{
                    [data writeToFile:offlinePath atomically:YES];
                    UIImage *img = [UIImage imageWithData:data];
                    if (img) {
                        [weakSelf.memoryCache setObject:img forKey:key];
                    }
                });
            }
        }];
    }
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
    unsigned long long bytes = 0;
    for (NSString *file in files) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:[self.diskCacheDir stringByAppendingPathComponent:file] error:nil];
        bytes += [attrs fileSize];
    }
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
    return [NSString stringWithFormat:@"%.1f MB", bytes / (1024.0 * 1024.0)];
}

@end
