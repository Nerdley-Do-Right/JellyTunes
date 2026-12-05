#import "JTLogger.h"

static unsigned long long const kMaxLogBytes = 512 * 1024;

@interface JTLogger ()
@property (nonatomic, copy) NSString *logPath;
@property (nonatomic, strong) NSDateFormatter *formatter;
@property (nonatomic, strong) dispatch_queue_t logQueue;
@end

@implementation JTLogger

+ (instancetype)sharedLogger {
    static JTLogger *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTLogger alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        _logPath = [[docs objectAtIndex:0] stringByAppendingPathComponent:@"jellytunes.log"];
        _formatter = [[NSDateFormatter alloc] init];
        _formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";
        _logQueue = dispatch_queue_create("com.nerdleydoright.evertunes.logger", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)logLevel:(NSString *)level component:(NSString *)component format:(NSString *)format, ... {

    if (!format) return;
    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);

    NSString *timestamp = [self.formatter stringFromDate:[NSDate date]];
    NSString *line = [NSString stringWithFormat:@"[%@] [%@] [%@] %@\n",
                      timestamp, level ?: @"INFO", component ?: @"App", message];

    dispatch_async(self.logQueue, ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        if ([fm fileExistsAtPath:self.logPath]) {
            NSDictionary *attrs = [fm attributesOfItemAtPath:self.logPath error:nil];
            if ([attrs fileSize] > kMaxLogBytes) {
                [fm removeItemAtPath:self.logPath error:nil];
            }
        }
        if (![fm fileExistsAtPath:self.logPath]) {
            [line writeToFile:self.logPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        } else {
            NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:self.logPath];
            if (fh) {
                [fh seekToEndOfFile];
                [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
                [fh closeFile];
            }
        }
    });
}

- (void)logError:(NSError *)error component:(NSString *)component context:(NSString *)context {
    if (!error) return;
    [self logLevel:@"ERROR"
         component:component
            format:@"%@: %@ (%@ %ld)", context ?: @"Error", error.localizedDescription, error.domain, (long)error.code];
}

- (NSString *)readLogContents {
    __block NSString *contents = nil;
    dispatch_sync(self.logQueue, ^{
        if ([[NSFileManager defaultManager] fileExistsAtPath:self.logPath]) {
            contents = [NSString stringWithContentsOfFile:self.logPath encoding:NSUTF8StringEncoding error:nil];
        }
    });
    return contents.length > 0 ? contents : @"No log entries recorded yet.";
}

- (void)clearLog {
    dispatch_sync(self.logQueue, ^{
        [[NSFileManager defaultManager] removeItemAtPath:self.logPath error:nil];
    });
}

- (NSString *)formattedLogFileSize {
    __block unsigned long long bytes = 0;
    dispatch_sync(self.logQueue, ^{
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:self.logPath error:nil];
        bytes = [attrs fileSize];
    });
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
}

@end
