#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "JTTrack.h"

typedef NS_ENUM(NSInteger, JTRepeatMode) {
    JTRepeatModeOff = 0,
    JTRepeatModeAll = 1,
    JTRepeatModeOne = 2
};

extern NSString * const JTAudioPlayerStateDidChangeNotification;
extern NSString * const JTAudioPlayerProgressDidChangeNotification;
extern NSString * const JTAudioPlayerQueueDidChangeNotification;

@interface JTAudioPlayer : NSObject

+ (instancetype)sharedPlayer;

@property (nonatomic, readonly) JTTrack *currentTrack;
@property (nonatomic, readonly) NSArray *queue;
@property (nonatomic, readonly) NSInteger currentIndex;
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) BOOL isPlayingLocalFile;
@property (nonatomic, readonly) NSTimeInterval currentTime;
@property (nonatomic, readonly) NSTimeInterval duration;

@property (nonatomic, assign) BOOL shuffleEnabled;
@property (nonatomic, assign) JTRepeatMode repeatMode;

#pragma mark - Queue & Playback Control

- (void)playTracks:(NSArray *)tracks startingAtIndex:(NSInteger)index;

- (void)playTrack:(JTTrack *)track;

- (void)enqueueTrack:(JTTrack *)track;

- (void)playTrackNext:(JTTrack *)track;

- (void)removeTrackAtIndex:(NSInteger)index;

- (void)playIndex:(NSInteger)index;

- (void)togglePlayPause;
- (void)play;
- (void)pause;
- (void)nextTrack;
- (void)previousTrack;
- (void)seekToTime:(NSTimeInterval)seconds;
- (void)stop;

- (void)handleRemoteControlEvent:(UIEvent *)event;

@end
