#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>

@interface JTHTTPSAudioResourceLoader : NSObject <AVAssetResourceLoaderDelegate>

+ (NSURL *)customSchemeURLForHTTPSURL:(NSURL *)httpsURL;

- (void)cancelAllRequests;

@end
