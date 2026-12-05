#import <Foundation/Foundation.h>
#import "JTTrack.h"

extern NSString * const JTDownloadsDidUpdateNotification;
extern NSString * const JTDownloadsProgressNotification;

@interface JTDownloadManager : NSObject

+ (instancetype)sharedManager;

- (NSArray *)downloadedTracks;

- (NSArray *)activeDownloadingTracks;

- (float)progressForTrackId:(NSString *)trackId;

- (BOOL)isTrackDownloaded:(NSString *)trackId;
- (BOOL)isTrackDownloading:(NSString *)trackId;
- (NSURL *)localURLForTrackId:(NSString *)trackId;

- (void)downloadTrack:(JTTrack *)track;
- (void)downloadTracks:(NSArray *)tracks;

- (void)deleteDownloadForTrackId:(NSString *)trackId;
- (void)deleteAllDownloads;

- (NSString *)formattedTotalDownloadsSize;

@end
