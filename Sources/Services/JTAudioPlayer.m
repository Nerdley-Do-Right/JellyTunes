#import "JTAudioPlayer.h"
#import "JTJellyfinClient.h"
#import "JTDownloadManager.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTHTTPSAudioResourceLoader.h"
#import "JTLogger.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

NSString * const JTAudioPlayerStateDidChangeNotification    = @"JTAudioPlayerStateDidChangeNotification";
NSString * const JTAudioPlayerProgressDidChangeNotification = @"JTAudioPlayerProgressDidChangeNotification";
NSString * const JTAudioPlayerQueueDidChangeNotification    = @"JTAudioPlayerQueueDidChangeNotification";

@interface JTAudioPlayer ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) id timeObserver;
@property (nonatomic, strong) JTHTTPSAudioResourceLoader *resourceLoader;
@property (nonatomic, strong) dispatch_queue_t loaderQueue;
@property (nonatomic, strong) dispatch_queue_t nowPlayingQueue;

@property (nonatomic, strong) NSMutableArray *activeQueue;
@property (nonatomic, strong) NSArray *originalQueue;
@property (nonatomic, assign) NSInteger currentIndex;
@property (nonatomic, assign) BOOL isPlaying;
@property (nonatomic, assign) BOOL isPlayingLocalFile;
@property (nonatomic, strong) UIImage *currentArtwork;
@end

@implementation JTAudioPlayer

+ (instancetype)sharedPlayer {
    static JTAudioPlayer *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTAudioPlayer alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _activeQueue = [NSMutableArray array];
        _currentIndex = -1;
        _loaderQueue = dispatch_queue_create("com.nerdleydoright.evertunes.resourceloader", DISPATCH_QUEUE_SERIAL);
        _nowPlayingQueue = dispatch_queue_create("com.nerdleydoright.evertunes.nowplaying", DISPATCH_QUEUE_SERIAL);
        [self configureAudioSession];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(playerItemDidFinish:)
                                                     name:AVPlayerItemDidPlayToEndTimeNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(playerItemFailed:)
                                                     name:AVPlayerItemFailedToPlayToEndTimeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {

    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (self.timeObserver && self.player) {
        [self.player removeTimeObserver:self.timeObserver];
    }
}

- (void)configureAudioSession {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback error:nil];
    [session setActive:YES error:nil];
}

#pragma mark - Accessors

- (JTTrack *)currentTrack {
    if (self.currentIndex >= 0 && self.currentIndex < (NSInteger)self.activeQueue.count) {
        return self.activeQueue[self.currentIndex];
    }
    return nil;
}

- (NSArray *)queue {
    return [self.activeQueue copy];
}

- (NSTimeInterval)currentTime {
    if (!self.player || !self.player.currentItem) return 0;

    CMTime t = self.player.currentTime;
    if (CMTIME_IS_INVALID(t) || CMTIME_IS_INDEFINITE(t)) return 0;
    return MAX(0, CMTimeGetSeconds(t));
}

- (NSTimeInterval)duration {
    JTTrack *track = self.currentTrack;
    if (self.player.currentItem) {
        CMTime d = self.player.currentItem.duration;
        if (CMTIME_IS_NUMERIC(d)) {
            double secs = CMTimeGetSeconds(d);
            if (secs > 0) return secs;
        }
    }
    return track ? track.durationSeconds : 0;
}

#pragma mark - Queue & Playback Control

- (void)playTracks:(NSArray *)tracks startingAtIndex:(NSInteger)index {
    if (tracks.count == 0) return;

    self.originalQueue = [tracks copy];
    if (self.shuffleEnabled) {
        JTTrack *chosen = (index >= 0 && index < (NSInteger)tracks.count) ? tracks[index] : tracks[0];
        [self rebuildShuffledQueueKeepingTrack:chosen];
        self.currentIndex = 0;
    } else {
        self.activeQueue = [tracks mutableCopy];
        self.currentIndex = MAX(0, MIN(index, (NSInteger)tracks.count - 1));
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
    [self loadAndPlayCurrentTrack];
}

- (void)playTrack:(JTTrack *)track {
    if (!track) return;
    [self playTracks:@[track] startingAtIndex:0];
}

- (void)enqueueTrack:(JTTrack *)track {
    if (!track) return;
    if (self.activeQueue.count == 0) {
        [self playTrack:track];
        return;
    }
    [self.activeQueue addObject:track];
    NSMutableArray *orig = [self.originalQueue mutableCopy] ?: [NSMutableArray array];
    [orig addObject:track];
    self.originalQueue = orig;
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
}

- (void)playTrackNext:(JTTrack *)track {
    if (!track) return;
    if (self.activeQueue.count == 0 || self.currentIndex < 0) {
        [self playTrack:track];
        return;
    }
    NSInteger insertIdx = MIN(self.currentIndex + 1, (NSInteger)self.activeQueue.count);
    [self.activeQueue insertObject:track atIndex:insertIdx];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
}

- (void)removeTrackAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.activeQueue.count) return;
    BOOL removingCurrent = (index == self.currentIndex);
    [self.activeQueue removeObjectAtIndex:index];

    if (self.activeQueue.count == 0) {
        [self stop];
        return;
    }

    if (index < self.currentIndex) {
        self.currentIndex--;
    } else if (removingCurrent) {
        if (self.currentIndex >= (NSInteger)self.activeQueue.count) {
            self.currentIndex = self.activeQueue.count - 1;
        }
        [self loadAndPlayCurrentTrack];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
}

- (void)playIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.activeQueue.count) return;
    self.currentIndex = index;
    [self loadAndPlayCurrentTrack];
}

- (void)loadAndPlayCurrentTrack {
    JTTrack *track = self.currentTrack;
    if (!track) {
        [self stop];
        return;
    }

    if (self.timeObserver && self.player) {
        [self.player removeTimeObserver:self.timeObserver];
        self.timeObserver = nil;
    }
    [self.resourceLoader cancelAllRequests];
    self.resourceLoader = nil;
    self.currentArtwork = nil;

    NSURL *localURL = nil;
    JTSettings *s = [JTSettings sharedSettings];
    if (s.preferDownloadedFiles || s.offlineMode) {
        localURL = [[JTDownloadManager sharedManager] localURLForTrackId:track.itemId];
    }

    AVPlayerItem *item = nil;
    if (localURL) {
        self.isPlayingLocalFile = YES;
        item = [AVPlayerItem playerItemWithURL:localURL];
    } else if (s.offlineMode) {

        self.isPlayingLocalFile = NO;
        [self nextTrack];
        return;
    } else {
        self.isPlayingLocalFile = NO;
        NSURL *streamURL = [[JTJellyfinClient sharedClient] streamURLForTrack:track];
        if (!streamURL) return;

        if ([streamURL.scheme.lowercaseString isEqualToString:@"https"] && s.allowUntrustedHTTPS) {
            NSURL *customURL = [JTHTTPSAudioResourceLoader customSchemeURLForHTTPSURL:streamURL];
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:customURL options:nil];
            self.resourceLoader = [[JTHTTPSAudioResourceLoader alloc] init];
            [asset.resourceLoader setDelegate:self.resourceLoader queue:self.loaderQueue];
            item = [AVPlayerItem playerItemWithAsset:asset];
        } else {
            item = [AVPlayerItem playerItemWithURL:streamURL];
        }
    }

    if (!self.player) {
        self.player = [AVPlayer playerWithPlayerItem:item];
    } else {
        [self.player replaceCurrentItemWithPlayerItem:item];
    }

    __weak typeof(self) weakSelf = self;
    self.timeObserver = [self.player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2)
                                                                 queue:dispatch_get_main_queue()
                                                            usingBlock:^(CMTime time) {
        [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerProgressDidChangeNotification object:weakSelf];
    }];

    [self.player play];
    self.isPlaying = YES;

    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerStateDidChangeNotification object:self];

    if (s.showAlbumArt) {
        [[JTImageCache sharedCache] loadImageForItemId:[track artworkItemId] maxWidth:500 completion:^(UIImage *image) {
            if (weakSelf.currentTrack == track && image) {
                weakSelf.currentArtwork = image;
                [weakSelf updateNowPlayingInfo];
            }
        }];
    }
}

- (void)togglePlayPause {
    if (!self.currentTrack) return;
    if (self.isPlaying) {
        [self pause];
    } else {
        [self play];
    }
}

- (void)play {
    if (!self.player || !self.currentTrack) return;
    [self.player play];
    self.isPlaying = YES;
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerStateDidChangeNotification object:self];
}

- (void)pause {
    if (!self.player) return;
    [self.player pause];
    self.isPlaying = NO;
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerStateDidChangeNotification object:self];
}

- (void)nextTrack {
    if (self.activeQueue.count == 0) return;

    if (self.repeatMode == JTRepeatModeOne) {
        [self seekToTime:0];
        [self play];
        return;
    }

    NSInteger nextIdx = self.currentIndex + 1;
    if (nextIdx >= (NSInteger)self.activeQueue.count) {
        if (self.repeatMode == JTRepeatModeAll) {
            nextIdx = 0;
        } else {
            [self pause];
            [self seekToTime:0];
            return;
        }
    }
    self.currentIndex = nextIdx;
    [self loadAndPlayCurrentTrack];
}

- (void)previousTrack {
    if (self.activeQueue.count == 0) return;

    if (self.currentTime > 3.0) {
        [self seekToTime:0];
        return;
    }
    NSInteger prevIdx = self.currentIndex - 1;
    if (prevIdx < 0) {
        prevIdx = (self.repeatMode == JTRepeatModeAll) ? ((NSInteger)self.activeQueue.count - 1) : 0;
    }
    self.currentIndex = prevIdx;
    [self loadAndPlayCurrentTrack];
}

- (void)seekToTime:(NSTimeInterval)seconds {
    if (!self.player) return;
    CMTime target = CMTimeMakeWithSeconds(MAX(0, seconds), NSEC_PER_SEC);
    __weak typeof(self) weakSelf = self;
    [self.player seekToTime:target completionHandler:^(BOOL finished) {
        [weakSelf updateNowPlayingInfo];
        [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerProgressDidChangeNotification object:weakSelf];
    }];
}

- (void)stop {
    if (self.timeObserver && self.player) {
        [self.player removeTimeObserver:self.timeObserver];
        self.timeObserver = nil;
    }
    [self.player pause];
    [self.player replaceCurrentItemWithPlayerItem:nil];
    [self.resourceLoader cancelAllRequests];
    self.resourceLoader = nil;
    [self.activeQueue removeAllObjects];
    self.originalQueue = nil;
    self.currentIndex = -1;
    self.isPlaying = NO;
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerStateDidChangeNotification object:self];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
}

#pragma mark - Shuffle

- (void)setShuffleEnabled:(BOOL)shuffleEnabled {
    if (_shuffleEnabled == shuffleEnabled) return;
    _shuffleEnabled = shuffleEnabled;

    JTTrack *current = self.currentTrack;
    if (self.originalQueue.count == 0) return;

    if (shuffleEnabled) {
        [self rebuildShuffledQueueKeepingTrack:current];
        self.currentIndex = 0;
    } else {
        self.activeQueue = [self.originalQueue mutableCopy];
        NSInteger idx = current ? [self.activeQueue indexOfObject:current] : 0;
        self.currentIndex = (idx != NSNotFound) ? idx : 0;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:JTAudioPlayerQueueDidChangeNotification object:self];
}

- (void)rebuildShuffledQueueKeepingTrack:(JTTrack *)keepTrack {
    NSMutableArray *pool = [self.originalQueue mutableCopy];
    if (keepTrack) {
        [pool removeObject:keepTrack];
    }
    for (NSInteger i = (NSInteger)pool.count - 1; i > 0; i--) {
        NSInteger j = arc4random_uniform((u_int32_t)(i + 1));
        [pool exchangeObjectAtIndex:i withObjectAtIndex:j];
    }
    if (keepTrack) {
        [pool insertObject:keepTrack atIndex:0];
    }
    self.activeQueue = pool;
}

#pragma mark - Notifications & Remote Control

- (void)playerItemDidFinish:(NSNotification *)note {
    if (note.object == self.player.currentItem) {
        [self nextTrack];
    }
}

- (void)playerItemFailed:(NSNotification *)note {
    NSError *err = note.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey];
    [[JTLogger sharedLogger] logError:err component:@"AudioPlayer" context:self.currentTrack.title ?: @"Playback"];
}

- (void)updateNowPlayingInfo {
    JTTrack *track = self.currentTrack;
    if (!track) {
        [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
        return;
    }

    NSTimeInterval dur = self.duration;
    NSTimeInterval cur = self.currentTime;
    BOOL playing = self.isPlaying;
    UIImage *artImg = self.currentArtwork;

    dispatch_async(self.nowPlayingQueue, ^{
        NSMutableDictionary *info = [NSMutableDictionary dictionary];
        info[MPMediaItemPropertyTitle] = track.title ?: @"Unknown Track";
        info[MPMediaItemPropertyArtist] = track.artist ?: @"Unknown Artist";
        info[MPMediaItemPropertyAlbumTitle] = track.album ?: @"";
        info[MPMediaItemPropertyPlaybackDuration] = @(dur);
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(cur);
        info[MPNowPlayingInfoPropertyPlaybackRate] = @(playing ? 1.0 : 0.0);

        if (artImg) {
            MPMediaItemArtwork *art = [[MPMediaItemArtwork alloc] initWithImage:artImg];
            info[MPMediaItemPropertyArtwork] = art;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
        });
    });
}

- (void)handleRemoteControlEvent:(UIEvent *)event {
    if (event.type != UIEventTypeRemoteControl) return;
    switch (event.subtype) {
        case UIEventSubtypeRemoteControlPlay:
            [self play];
            break;
        case UIEventSubtypeRemoteControlPause:
            [self pause];
            break;
        case UIEventSubtypeRemoteControlTogglePlayPause:
            [self togglePlayPause];
            break;
        case UIEventSubtypeRemoteControlNextTrack:
            [self nextTrack];
            break;
        case UIEventSubtypeRemoteControlPreviousTrack:
            [self previousTrack];
            break;
        default:
            break;
    }
}

@end
