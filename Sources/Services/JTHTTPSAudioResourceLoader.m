#import "JTHTTPSAudioResourceLoader.h"
#import "JTJellyfinClient.h"
#import "JTLogger.h"

static NSString * const kCustomHTTPSScheme = @"jellytunes-https://";

@interface JTHTTPSAudioResourceLoader ()
@property (nonatomic, strong) NSMutableDictionary *tokensByRequest;
@end

@implementation JTHTTPSAudioResourceLoader

+ (NSURL *)customSchemeURLForHTTPSURL:(NSURL *)httpsURL {
    if (!httpsURL) return nil;
    NSString *abs = httpsURL.absoluteString;
    if ([abs.lowercaseString hasPrefix:@"https://"]) {
        return [NSURL URLWithString:[kCustomHTTPSScheme stringByAppendingString:[abs substringFromIndex:8]]];
    }
    return httpsURL;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _tokensByRequest = [NSMutableDictionary dictionary];
    }
    return self;
}

- (NSURL *)originalURLFromLoadingRequest:(AVAssetResourceLoadingRequest *)loadingRequest {
    NSString *abs = loadingRequest.request.URL.absoluteString;
    if ([abs hasPrefix:kCustomHTTPSScheme]) {
        return [NSURL URLWithString:[@"https://" stringByAppendingString:[abs substringFromIndex:kCustomHTTPSScheme.length]]];
    }
    return loadingRequest.request.URL;
}

#pragma mark - AVAssetResourceLoaderDelegate (iOS 6.1 SDK)

- (BOOL)resourceLoader:(AVAssetResourceLoader *)resourceLoader
shouldWaitForLoadingOfRequestedResource:(AVAssetResourceLoadingRequest *)loadingRequest {
    // Bridge custom scheme to HTTPS
    NSURL *targetURL = [self originalURLFromLoadingRequest:loadingRequest];
    if (!targetURL) return NO;

    NSMutableURLRequest *req = [loadingRequest.request mutableCopy];
    req.URL = targetURL;
    req.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    req.timeoutInterval = 30.0;

    NSValue *key = [NSValue valueWithNonretainedObject:loadingRequest];

    id token = [[JTJellyfinClient sharedClient] startDataRequest:req completion:^(NSData *data, NSURLResponse *response, NSError *error) {
        @synchronized (self.tokensByRequest) {
            [self.tokensByRequest removeObjectForKey:key];
        }

        if (error) {
            [[JTLogger sharedLogger] logError:error component:@"AudioStream" context:targetURL.path];
            [loadingRequest finishLoadingWithError:error];
            return;
        }

        [loadingRequest finishLoadingWithResponse:response data:data redirect:nil];
    }];

    @synchronized (self.tokensByRequest) {
        if (token) self.tokensByRequest[key] = token;
    }
    return YES;
}

- (void)cancelAllRequests {
    @synchronized (self.tokensByRequest) {
        for (id token in [self.tokensByRequest allValues]) {
            [[JTJellyfinClient sharedClient] cancelRequest:token];
        }
        [self.tokensByRequest removeAllObjects];
    }
}

@end
