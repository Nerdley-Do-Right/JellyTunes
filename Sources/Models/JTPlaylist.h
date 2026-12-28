#import <Foundation/Foundation.h>

@interface JTPlaylist : NSObject <NSCoding>

@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *imageTag;
@property (nonatomic, assign) NSInteger trackCount;
@property (nonatomic, assign) NSTimeInterval durationSeconds;
@property (nonatomic, assign) BOOL isLocal;
@property (nonatomic, assign) BOOL isPublic;

+ (instancetype)playlistFromJSON:(NSDictionary *)json;

@end
