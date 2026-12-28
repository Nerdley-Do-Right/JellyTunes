#import <Foundation/Foundation.h>

@interface JTTrack : NSObject <NSCoding>

@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, copy) NSString *albumId;
@property (nonatomic, copy) NSString *artistId;
@property (nonatomic, copy) NSString *imageTag;
@property (nonatomic, copy) NSString *container;
@property (nonatomic, copy) NSString *audioCodec;
@property (nonatomic, copy) NSString *playlistItemId;
@property (nonatomic, assign) NSTimeInterval durationSeconds;
@property (nonatomic, assign) NSInteger trackNumber;
@property (nonatomic, assign) NSInteger discNumber;
@property (nonatomic, assign) NSInteger bitrate;
@property (nonatomic, assign) BOOL isFavorite;

+ (instancetype)trackFromJSON:(NSDictionary *)json;

- (NSString *)formattedDuration;

- (BOOL)isNativeIOS7AudioFormat;

- (NSString *)artworkItemId;

@end
