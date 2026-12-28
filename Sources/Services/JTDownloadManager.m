#import "JTDownloadManager.h"
#import "JTJellyfinClient.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTLogger.h"

NSString * const JTDownloadsDidUpdateNotification = @"JTDownloadsDidUpdateNotification";
NSString * const JTDownloadsProgressNotification  = @"JTDownloadsProgressNotification";

@interface JTDownloadTask : NSObject <NSURLConnectionDataDelegate>
@property (nonatomic, strong) JTTrack *track;
@property (nonatomic, copy) NSString *tempPath;
@property (nonatomic, copy) NSString *destPath;
@property (nonatomic, copy) NSString *filename;
@property (nonatomic, strong) NSURLConnection *connection;
@property (nonatomic, strong) NSFileHandle *fileHandle;
@property (nonatomic, assign) long long expectedBytes;
@property (nonatomic, assign) long long receivedBytes;
@property (nonatomic, assign) float progress;
@property (nonatomic, copy) void (^onComplete)(JTDownloadTask *task, BOOL success, NSError *error);
@property (nonatomic, copy) void (^onProgress)(JTDownloadTask *task);
@end

@implementation JTDownloadTask

- (void)startWithURL:(NSURL *)url {
    [[NSFileManager defaultManager] createFileAtPath:self.tempPath contents:nil attributes:nil];
    self.fileHandle = [NSFileHandle fileHandleForWritingAtPath:self.tempPath];
    NSURLRequest *req = [NSURLRequest requestWithURL:url
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:60.0];
    self.connection = [[NSURLConnection alloc] initWithRequest:req delegate:self startImmediately:YES];
}

- (void)connection:(NSURLConnection *)connection willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge {
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
        [JTSettings sharedSettings].allowUntrustedHTTPS &&
        challenge.protectionSpace.serverTrust != NULL) {
        NSURLCredential *cred = [NSURLCredential credentialForTrust:challenge.protectionSpace.serverTrust];
        [challenge.sender useCredential:cred forAuthenticationChallenge:challenge];
        return;
    }
    [challenge.sender performDefaultHandlingForAuthenticationChallenge:challenge];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    self.expectedBytes = response.expectedContentLength;
    self.receivedBytes = 0;
    self.progress = 0.0f;
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    [self.fileHandle writeData:data];
    self.receivedBytes += data.length;
    if (self.expectedBytes > 0) {
        self.progress = MIN(1.0f, (float)self.receivedBytes / (float)self.expectedBytes);
    }
    if (self.onProgress) self.onProgress(self);
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    self.progress = 1.0f;
    if (self.onComplete) self.onComplete(self, YES, nil);
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    [self.fileHandle closeFile];
    self.fileHandle = nil;
    [[NSFileManager defaultManager] removeItemAtPath:self.tempPath error:nil];
    if (self.onComplete) self.onComplete(self, NO, error);
}

@end

#pragma mark - JTDownloadManager

@interface JTDownloadManager ()
@property (nonatomic, copy) NSString *downloadsDir;
@property (nonatomic, copy) NSString *indexPath;
@property (nonatomic, strong) NSMutableDictionary *tracksById;
@property (nonatomic, strong) NSMutableDictionary *filenamesById;
@property (nonatomic, strong) NSMutableDictionary *activeTasksById;
@property (nonatomic, strong) dispatch_queue_t indexQueue;
@end

@implementation JTDownloadManager

+ (instancetype)sharedManager {
    static JTDownloadManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTDownloadManager alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        _downloadsDir = [[docs objectAtIndex:0] stringByAppendingPathComponent:@"Downloads"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_downloadsDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
        _indexPath = [_downloadsDir stringByAppendingPathComponent:@"index.dat"];
        _activeTasksById = [NSMutableDictionary dictionary];
        _indexQueue = dispatch_queue_create("com.nerdleydoright.evertunes.dlindex", DISPATCH_QUEUE_SERIAL);
        [self loadIndex];
    }
    return self;
}

- (void)loadIndex {
    NSDictionary *saved = [NSKeyedUnarchiver unarchiveObjectWithFile:self.indexPath];
    if ([saved isKindOfClass:[NSDictionary class]]) {
        _tracksById = [saved[@"tracks"] mutableCopy] ?: [NSMutableDictionary dictionary];
        _filenamesById = [saved[@"files"] mutableCopy] ?: [NSMutableDictionary dictionary];
    } else {
        _tracksById = [NSMutableDictionary dictionary];
        _filenamesById = [NSMutableDictionary dictionary];
    }
}

- (void)saveIndex {
    NSDictionary *tracksCopy = [self.tracksById copy] ?: @{};
    NSDictionary *filesCopy = [self.filenamesById copy] ?: @{};
    NSString *path = [self.indexPath copy];
    dispatch_async(self.indexQueue, ^{
        NSDictionary *payload = @{
            @"tracks": tracksCopy,
            @"files": filesCopy
        };
        [NSKeyedArchiver archiveRootObject:payload toFile:path];
    });
}

- (void)notifyUpdate {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:JTDownloadsDidUpdateNotification object:self];
    });
}

- (NSArray *)downloadedTracks {
    NSArray *all = [self.tracksById allValues];
    return [all sortedArrayUsingComparator:^NSComparisonResult(JTTrack *a, JTTrack *b) {
        NSComparisonResult albumCmp = [a.album localizedCaseInsensitiveCompare:b.album];
        if (albumCmp != NSOrderedSame) return albumCmp;
        if (a.trackNumber != b.trackNumber) return a.trackNumber < b.trackNumber ? NSOrderedAscending : NSOrderedDescending;
        return [a.title localizedCaseInsensitiveCompare:b.title];
    }];
}

- (NSArray *)activeDownloadingTracks {
    NSMutableArray *list = [NSMutableArray array];
    @synchronized (self.activeTasksById) {
        for (JTDownloadTask *t in [self.activeTasksById allValues]) {
            if (t.track) [list addObject:t.track];
        }
    }
    return list;
}

- (float)progressForTrackId:(NSString *)trackId {
    if (trackId.length == 0) return 0.0f;
    @synchronized (self.activeTasksById) {
        JTDownloadTask *task = self.activeTasksById[trackId];
        return task ? task.progress : 0.0f;
    }
}

- (BOOL)isTrackDownloaded:(NSString *)trackId {
    if (trackId.length == 0) return NO;
    return [self localURLForTrackId:trackId] != nil;
}

- (BOOL)isTrackDownloading:(NSString *)trackId {
    if (trackId.length == 0) return NO;
    @synchronized (self.activeTasksById) {
        return self.activeTasksById[trackId] != nil;
    }
}

- (NSURL *)localURLForTrackId:(NSString *)trackId {
    NSString *filename = self.filenamesById[trackId];
    if (filename.length == 0) return nil;
    NSString *fullPath = [self.downloadsDir stringByAppendingPathComponent:filename];
    if ([[NSFileManager defaultManager] fileExistsAtPath:fullPath]) {
        return [NSURL fileURLWithPath:fullPath];
    }
    return nil;
}

- (NSString *)fileExtensionForTrack:(JTTrack *)track {
    if ([track isNativeIOS7AudioFormat] && [JTSettings sharedSettings].streamingMode != JTStreamingModeAlwaysTranscode) {
        if (track.container.length > 0 && [track.container rangeOfString:@","].location == NSNotFound) {
            return track.container;
        }
        return @"m4a";
    }
    return [JTSettings sharedSettings].transcodeCodec ?: @"mp3";
}

- (void)downloadTrack:(JTTrack *)track {
    if (!track || track.itemId.length == 0) return;
    if ([self isTrackDownloaded:track.itemId] || [self isTrackDownloading:track.itemId]) return;

    NSURL *url = [[JTJellyfinClient sharedClient] downloadURLForTrack:track];
    if (!url) return;

    NSString *ext = [self fileExtensionForTrack:track];
    NSString *filename = [NSString stringWithFormat:@"%@.%@", track.itemId, ext];
    NSString *destPath = [self.downloadsDir stringByAppendingPathComponent:filename];
    NSString *tempPath = [self.downloadsDir stringByAppendingPathComponent:[filename stringByAppendingString:@".part"]];

    JTDownloadTask *task = [[JTDownloadTask alloc] init];
    task.track = track;
    task.filename = filename;
    task.destPath = destPath;
    task.tempPath = tempPath;

    __weak typeof(self) weakSelf = self;
    task.onProgress = ^(JTDownloadTask *t) {
        [[NSNotificationCenter defaultCenter] postNotificationName:JTDownloadsProgressNotification
                                                            object:weakSelf
                                                          userInfo:@{@"trackId": t.track.itemId, @"progress": @(t.progress)}];
    };
    task.onComplete = ^(JTDownloadTask *t, BOOL success, NSError *error) {
        @synchronized (weakSelf.activeTasksById) {
            [weakSelf.activeTasksById removeObjectForKey:t.track.itemId];
        }
        if (success) {
            NSFileManager *fm = [NSFileManager defaultManager];
            [fm removeItemAtPath:t.destPath error:nil];
            NSError *moveErr = nil;
            if ([fm moveItemAtPath:t.tempPath toPath:t.destPath error:&moveErr]) {
                @synchronized (weakSelf) {
                    weakSelf.tracksById[t.track.itemId] = t.track;
                    weakSelf.filenamesById[t.track.itemId] = t.filename;
                    [weakSelf saveIndex];
                }
                [[JTImageCache sharedCache] cacheOfflineArtworkForItemId:[t.track artworkItemId]];
                if (t.track.itemId.length > 0 && ![t.track.itemId isEqualToString:[t.track artworkItemId]]) {
                    [[JTImageCache sharedCache] cacheOfflineArtworkForItemId:t.track.itemId];
                }
                JTLogInfo(@"Download", @"Saved offline track: %@", t.track.title);
            } else {
                [[JTLogger sharedLogger] logError:moveErr component:@"Download" context:t.track.title];
            }
        } else {
            [[JTLogger sharedLogger] logError:error component:@"Download" context:t.track.title];
        }
        [weakSelf notifyUpdate];
    };

    @synchronized (self.activeTasksById) {
        self.activeTasksById[track.itemId] = task;
    }
    [self notifyUpdate];

    dispatch_async(dispatch_get_main_queue(), ^{
        [task startWithURL:url];
    });
}

- (void)downloadTracks:(NSArray *)tracks {
    for (JTTrack *t in tracks) {
        [self downloadTrack:t];
    }
}

- (void)deleteDownloadForTrackId:(NSString *)trackId {
    if (trackId.length == 0) return;
    @synchronized (self) {
        NSString *filename = self.filenamesById[trackId];
        if (filename.length > 0) {
            NSString *fullPath = [self.downloadsDir stringByAppendingPathComponent:filename];
            [[NSFileManager defaultManager] removeItemAtPath:fullPath error:nil];
        }
        [self.tracksById removeObjectForKey:trackId];
        [self.filenamesById removeObjectForKey:trackId];
        [self saveIndex];
    }
    [self notifyUpdate];
}

- (void)deleteAllDownloads {
    @synchronized (self) {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSArray *files = [fm contentsOfDirectoryAtPath:self.downloadsDir error:nil];
        for (NSString *f in files) {
            [fm removeItemAtPath:[self.downloadsDir stringByAppendingPathComponent:f] error:nil];
        }
        [self.tracksById removeAllObjects];
        [self.filenamesById removeAllObjects];
        [self saveIndex];
    }
    [self notifyUpdate];
}

- (NSString *)formattedTotalDownloadsSize {
    NSFileManager *fm = [NSFileManager defaultManager];
    unsigned long long totalBytes = 0;
    for (NSString *trackId in [self.filenamesById allKeys]) {
        NSString *filename = self.filenamesById[trackId];
        NSString *fullPath = [self.downloadsDir stringByAppendingPathComponent:filename];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullPath error:nil];
        totalBytes += [attrs fileSize];
    }
    double mb = totalBytes / (1024.0 * 1024.0);
    return [NSString stringWithFormat:@"%.1f MB", mb];
}

@end
