#import <Foundation/Foundation.h>

@interface JTLogger : NSObject

+ (instancetype)sharedLogger;

- (void)logLevel:(NSString *)level component:(NSString *)component format:(NSString *)format, ... NS_FORMAT_FUNCTION(3, 4);
- (void)logError:(NSError *)error component:(NSString *)component context:(NSString *)context;

- (NSString *)readLogContents;
- (void)clearLog;
- (NSString *)formattedLogFileSize;

@end

#define JTLogInfo(comp, fmt, ...)  [[JTLogger sharedLogger] logLevel:@"INFO"  component:comp format:fmt, ##__VA_ARGS__]
#define JTLogError(comp, fmt, ...) [[JTLogger sharedLogger] logLevel:@"ERROR" component:comp format:fmt, ##__VA_ARGS__]
