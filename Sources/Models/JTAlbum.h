#import <Foundation/Foundation.h>

@interface JTAlbum : NSObject

@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *imageTag;
@property (nonatomic, assign) NSInteger year;

+ (instancetype)albumFromJSON:(NSDictionary *)json;

@end
