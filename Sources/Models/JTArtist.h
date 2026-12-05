#import <Foundation/Foundation.h>

@interface JTArtist : NSObject

@property (nonatomic, copy) NSString *itemId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *imageTag;

+ (instancetype)artistFromJSON:(NSDictionary *)json;

@end
