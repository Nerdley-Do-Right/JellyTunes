#import "JTJellyfinClient.h"
#import "JTSettings.h"
#import "JTLogger.h"
#import <UIKit/UIKit.h>
#import <SystemConfiguration/SystemConfiguration.h>

NSString * const JTAuthSessionExpiredNotification = @"JTAuthSessionExpiredNotification";

#pragma mark - JTURLConnectionOperation (iOS 6 NSURLConnection wrapper with TLS Trust)

@interface JTURLConnectionOperation : NSObject <NSURLConnectionDataDelegate>
@property (nonatomic, strong) NSURLConnection *connection;
@property (nonatomic, strong) NSMutableData *buffer;
@property (nonatomic, strong) NSURLResponse *response;
@property (nonatomic, copy) void (^completion)(NSData *data, NSURLResponse *response, NSError *error);
@property (nonatomic, copy) void (^onFinish)(JTURLConnectionOperation *op);
@end

@implementation JTURLConnectionOperation

- (void)startWithRequest:(NSURLRequest *)request {
    self.buffer = [NSMutableData data];

    dispatch_async(dispatch_get_main_queue(), ^{
        self.connection = [[NSURLConnection alloc] initWithRequest:request delegate:self startImmediately:YES];
        if (!self.connection) {
            NSError *err = [NSError errorWithDomain:@"JellyTunesNet" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"Failed to start connection."}];
            if (self.completion) self.completion(nil, nil, err);
            if (self.onFinish) self.onFinish(self);
        }
    });
}

- (void)cancel {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.connection cancel];
        self.connection = nil;
        if (self.onFinish) self.onFinish(self);
    });
}

- (void)connection:(NSURLConnection *)connection willSendRequestForAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge {
    // Optional self-signed TLS trust
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
        [JTSettings sharedSettings].allowUntrustedHTTPS &&
        challenge.protectionSpace.serverTrust != NULL) {
        NSURLCredential *cred = [NSURLCredential credentialForTrust:challenge.protectionSpace.serverTrust];
        [challenge.sender useCredential:cred forAuthenticationChallenge:challenge];
        return;
    }
    [challenge.sender performDefaultHandlingForAuthenticationChallenge:challenge];
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response {
    self.response = response;
    [self.buffer setLength:0];
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data {
    [self.buffer appendData:data];
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection {
    if (self.completion) self.completion(self.buffer, self.response, nil);
    if (self.onFinish) self.onFinish(self);
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error {
    if (self.completion) self.completion(nil, self.response, error);
    if (self.onFinish) self.onFinish(self);
}

@end

#pragma mark - JTJellyfinClient

@interface JTJellyfinClient ()
@property (nonatomic, strong) NSMutableSet *activeOperations;
@property (nonatomic, copy) NSString *cacheDir;
@end

@implementation JTJellyfinClient

+ (instancetype)sharedClient {
    static JTJellyfinClient *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTJellyfinClient alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _activeOperations = [NSMutableSet set];
        NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        _cacheDir = [[docs objectAtIndex:0] stringByAppendingPathComponent:@"Cache"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_cacheDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil
                                                        error:nil];
    }
    return self;
}

- (id)startDataRequest:(NSURLRequest *)request
            completion:(void (^)(NSData *data, NSURLResponse *response, NSError *error))completion {
    JTURLConnectionOperation *op = [[JTURLConnectionOperation alloc] init];
    op.completion = completion;
    __weak typeof(self) weakSelf = self;
    op.onFinish = ^(JTURLConnectionOperation *finishedOp) {
        @synchronized (weakSelf.activeOperations) {
            [weakSelf.activeOperations removeObject:finishedOp];
        }
    };
    @synchronized (self.activeOperations) {
        [self.activeOperations addObject:op];
    }
    [op startWithRequest:request];
    return op;
}

- (void)cancelRequest:(id)requestToken {
    if ([requestToken isKindOfClass:[JTURLConnectionOperation class]]) {
        [(JTURLConnectionOperation *)requestToken cancel];
    }
}

#pragma mark - Helpers

- (NSString *)normalizedBaseURL:(NSString *)rawURL {
    NSString *trimmed = [rawURL stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([trimmed hasSuffix:@"/"]) {
        trimmed = [trimmed substringToIndex:trimmed.length - 1];
    }
    if (trimmed.length > 0 &&
        ![trimmed.lowercaseString hasPrefix:@"http://"] &&
        ![trimmed.lowercaseString hasPrefix:@"https://"]) {
        trimmed = [@"https://" stringByAppendingString:trimmed];
    }
    return trimmed;
}

- (NSString *)percentEncode:(NSString *)value {
    if (!value) return @"";
    CFStringRef escaped = CFURLCreateStringByAddingPercentEscapes(
        kCFAllocatorDefault,
        (__bridge CFStringRef)value,
        NULL,
        CFSTR("!*'();:@&=+$,/?%#[]"),
        kCFStringEncodingUTF8
    );
    return (__bridge_transfer NSString *)escaped ?: @"";
}

- (NSString *)sanitizedASCIIHeaderValue:(NSString *)raw {
    if (raw.length == 0) return @"";
    NSString *s = raw;
    s = [s stringByReplacingOccurrencesOfString:@"\u2018" withString:@"'"];
    s = [s stringByReplacingOccurrencesOfString:@"\u2019" withString:@"'"];
    s = [s stringByReplacingOccurrencesOfString:@"\u201C" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"\u201D" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"\"" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"\\" withString:@""];
    s = [s stringByFoldingWithOptions:NSDiacriticInsensitiveSearch locale:[NSLocale currentLocale]];

    NSMutableString *ascii = [NSMutableString stringWithCapacity:s.length];
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if (c >= 0x20 && c <= 0x7E) {
            [ascii appendFormat:@"%C", c];
        }
    }
    return [ascii stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (NSString *)authorizationHeaderValueIncludingToken:(BOOL)includeToken {
    JTSettings *s = [JTSettings sharedSettings];
    NSString *deviceName = [self sanitizedASCIIHeaderValue:[UIDevice currentDevice].name];
    if (deviceName.length == 0) deviceName = @"iOS Device";
    NSString *deviceId = [self sanitizedASCIIHeaderValue:s.deviceId];
    if (deviceId.length == 0) deviceId = @"JellyTunes-iOS";

    NSString *header = [NSString stringWithFormat:
                        @"MediaBrowser Client=\"JellyTunes\", Device=\"%@\", DeviceId=\"%@\", Version=\"1.0.0\"",
                        deviceName, deviceId];
    if (includeToken && s.accessToken.length > 0) {
        NSString *token = [self sanitizedASCIIHeaderValue:s.accessToken];
        if (token.length > 0) {
            header = [header stringByAppendingFormat:@", Token=\"%@\"", token];
        }
    }
    return header;
}

- (NSString *)authorizationHeaderValue {
    return [self authorizationHeaderValueIncludingToken:YES];
}

- (NSMutableURLRequest *)requestWithMethod:(NSString *)method
                                      path:(NSString *)path
                                   baseURL:(NSString *)overrideBase
                                  jsonBody:(id)bodyObject {
    NSString *base = overrideBase.length > 0 ? [self normalizedBaseURL:overrideBase] : [self normalizedBaseURL:[JTSettings sharedSettings].serverURL];
    NSString *fullURL = [NSString stringWithFormat:@"%@%@", base, path];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:fullURL]
                                                       cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                   timeoutInterval:20.0];
    req.HTTPMethod = method;
    BOOL isAuthCall = [path hasPrefix:@"/Users/AuthenticateByName"];
    NSString *authHeader = [self authorizationHeaderValueIncludingToken:!isAuthCall];
    [req setValue:authHeader forHTTPHeaderField:@"Authorization"];
    [req setValue:authHeader forHTTPHeaderField:@"X-Emby-Authorization"];
    if (!isAuthCall && [JTSettings sharedSettings].accessToken.length > 0) {
        [req setValue:[self sanitizedASCIIHeaderValue:[JTSettings sharedSettings].accessToken] forHTTPHeaderField:@"X-Emby-Token"];
    }
    [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];

    if (bodyObject) {
        NSData *jsonData = [NSJSONSerialization dataWithJSONObject:bodyObject options:0 error:nil];
        req.HTTPBody = jsonData;
        [req setValue:@"application/json; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
    }
    return req;
}

- (BOOL)isConnectivityError:(NSError *)error {
    if (![error.domain isEqualToString:NSURLErrorDomain]) return NO;
    switch (error.code) {
        case NSURLErrorNotConnectedToInternet:
        case NSURLErrorCannotFindHost:
        case NSURLErrorCannotConnectToHost:
        case NSURLErrorNetworkConnectionLost:
        case NSURLErrorDNSLookupFailed:
        case NSURLErrorTimedOut:
            return YES;
        default:
            return NO;
    }
}

- (void)performJSONRequest:(NSURLRequest *)request
                allowOfflineFallback:(BOOL)allowOffline
                completion:(void (^)(id json, NSInteger statusCode, NSError *error))completion {
    [self startDataRequest:request completion:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger statusCode = [(NSHTTPURLResponse *)response statusCode];
        if (error) {
            [[JTLogger sharedLogger] logError:error component:@"Network" context:request.URL.path ?: @"Request"];
            if (allowOffline && [self isConnectivityError:error] && ![JTSettings sharedSettings].offlineMode) {
                JTLogInfo(@"Offline", @"Connection unreachable (%@). Switching to Offline Mode automatically.", error.localizedDescription);
                [JTSettings sharedSettings].offlineMode = YES;
            }
            if (completion) completion(nil, statusCode, error);
            return;
        }

        id parsed = nil;
        NSError *jsonError = nil;
        if (statusCode < 200 || statusCode >= 300) {
            if (data.length > 0) {
                parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            }
            NSString *msg = [NSString stringWithFormat:@"Server returned HTTP %ld", (long)statusCode];
            JTLogError(@"HTTP", @"%@ for %@", msg, request.URL.path);

            BOOL isAuthCall = [request.URL.path hasSuffix:@"/Users/AuthenticateByName"];
            if (statusCode == 401 && !isAuthCall && [JTSettings sharedSettings].accessToken.length > 0) {
                JTLogError(@"Auth", @"Session expired or revoked (HTTP 401). Clearing saved session.");
                [[JTSettings sharedSettings] clearSession];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [[NSNotificationCenter defaultCenter] postNotificationName:JTAuthSessionExpiredNotification object:nil];
                });
            }

            NSError *httpErr = [NSError errorWithDomain:@"JellyTunesHTTP"
                                                   code:statusCode
                                               userInfo:@{NSLocalizedDescriptionKey: msg}];
            if (completion) completion(parsed, statusCode, httpErr);
            return;
        }

        if (data.length > 0) {
            parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
            if (jsonError) {
                [[JTLogger sharedLogger] logError:jsonError component:@"JSON" context:request.URL.path];
            }
        }

        if (completion) completion(parsed, statusCode, jsonError);
    }];
}

#pragma mark - Authentication

- (void)authenticateWithServerURL:(NSString *)serverURL
                         username:(NSString *)username
                         password:(NSString *)password
                       completion:(void (^)(BOOL success, NSString *errorMessage))completion {
    NSString *cleanURL = [self normalizedBaseURL:serverURL];
    if (cleanURL.length == 0 || username.length == 0) {
        if (completion) completion(NO, @"Please enter both a server URL and username.");
        return;
    }

    NSDictionary *body = @{
        @"Username": username,
        @"Pw": password ?: @""
    };

    NSMutableURLRequest *req = [self requestWithMethod:@"POST"
                                                  path:@"/Users/AuthenticateByName"
                                               baseURL:cleanURL
                                              jsonBody:body];

    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error || ![json isKindOfClass:[NSDictionary class]]) {
            NSString *msg = error.localizedDescription ?: @"Authentication failed.";
            if (statusCode == 401) {
                msg = @"Invalid username or password.";
            }
            JTLogError(@"Auth", @"Login failed for %@: %@", cleanURL, msg);
            if (completion) completion(NO, msg);
            return;
        }

        NSString *token = json[@"AccessToken"];
        NSDictionary *user = json[@"User"];
        NSString *userId = [user isKindOfClass:[NSDictionary class]] ? user[@"Id"] : nil;

        if (token.length == 0 || userId.length == 0) {
            JTLogError(@"Auth", @"Server response missing AccessToken or User.Id");
            if (completion) completion(NO, @"Server response did not contain a valid session token.");
            return;
        }

        JTSettings *s = [JTSettings sharedSettings];
        s.serverURL = cleanURL;
        s.username = username;
        s.userId = userId;
        s.accessToken = token;
        s.offlineMode = NO;
        JTLogInfo(@"Auth", @"Signed in as %@ on %@", username, cleanURL);

        if (completion) completion(YES, nil);
    }];
}

#pragma mark - Library & Search

- (void)fetchAlbumsWithSearch:(NSString *)searchTerm
                   completion:(void (^)(NSArray *albums, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSMutableString *path = [NSMutableString stringWithFormat:
                             @"/Users/%@/Items?IncludeItemTypes=MusicAlbum&Recursive=true&SortBy=SortName&SortOrder=Ascending&Fields=PrimaryImageAspectRatio,ProductionYear",
                             [self percentEncode:userId]];
    if (searchTerm.length > 0) {
        [path appendFormat:@"&SearchTerm=%@", [self percentEncode:searchTerm]];
    }

    NSURLRequest *req = [self requestWithMethod:@"GET" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:YES completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *items = [json isKindOfClass:[NSDictionary class]] ? json[@"Items"] : nil;
        NSMutableArray *result = [NSMutableArray array];
        if ([items isKindOfClass:[NSArray class]]) {
            for (NSDictionary *dict in items) {
                JTAlbum *album = [JTAlbum albumFromJSON:dict];
                if (album) [result addObject:album];
            }
        }
        if (completion) completion(result, nil);
    }];
}

- (void)fetchArtistsWithSearch:(NSString *)searchTerm
                    completion:(void (^)(NSArray *artists, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSMutableString *path = [NSMutableString stringWithFormat:
                             @"/Artists/AlbumArtists?UserId=%@&Recursive=true&SortBy=SortName&SortOrder=Ascending",
                             [self percentEncode:userId]];
    if (searchTerm.length > 0) {
        [path appendFormat:@"&SearchTerm=%@", [self percentEncode:searchTerm]];
    }

    NSURLRequest *req = [self requestWithMethod:@"GET" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:YES completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *items = [json isKindOfClass:[NSDictionary class]] ? json[@"Items"] : nil;
        NSMutableArray *result = [NSMutableArray array];
        if ([items isKindOfClass:[NSArray class]]) {
            for (NSDictionary *dict in items) {
                JTArtist *artist = [JTArtist artistFromJSON:dict];
                if (artist) [result addObject:artist];
            }
        }
        if (completion) completion(result, nil);
    }];
}

- (void)fetchTracksWithPath:(NSString *)path completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSURLRequest *req = [self requestWithMethod:@"GET" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:YES completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *items = [json isKindOfClass:[NSDictionary class]] ? json[@"Items"] : nil;
        NSMutableArray *result = [NSMutableArray array];
        if ([items isKindOfClass:[NSArray class]]) {
            for (NSDictionary *dict in items) {
                JTTrack *track = [JTTrack trackFromJSON:dict];
                if (track) [result addObject:track];
            }
        }
        if (completion) completion(result, nil);
    }];
}

- (void)fetchAllTracksWithSearch:(NSString *)searchTerm
                           limit:(NSInteger)limit
                      completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSMutableString *path = [NSMutableString stringWithFormat:
                             @"/Users/%@/Items?IncludeItemTypes=Audio&Recursive=true&SortBy=SortName&SortOrder=Ascending&Fields=MediaSources,AudioInfo&Limit=%ld",
                             [self percentEncode:userId], (long)(limit > 0 ? limit : 200)];
    if (searchTerm.length > 0) {
        [path appendFormat:@"&SearchTerm=%@", [self percentEncode:searchTerm]];
    }
    [self fetchTracksWithPath:path completion:completion];
}

- (void)fetchTracksForAlbumId:(NSString *)albumId
                   completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?ParentId=%@&IncludeItemTypes=Audio&SortBy=ParentIndexNumber,IndexNumber,SortName&SortOrder=Ascending&Fields=MediaSources",
                      [self percentEncode:userId], [self percentEncode:albumId]];
    [self fetchTracksWithPath:path completion:completion];
}

- (void)fetchTracksForArtistId:(NSString *)artistId
                    completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?ArtistIds=%@&IncludeItemTypes=Audio&Recursive=true&SortBy=Album,ParentIndexNumber,IndexNumber,SortName&SortOrder=Ascending&Fields=MediaSources",
                      [self percentEncode:userId], [self percentEncode:artistId]];
    [self fetchTracksWithPath:path completion:completion];
}

#pragma mark - Playlists & Offline Cache

- (NSString *)playlistsCachePath {
    return [self.cacheDir stringByAppendingPathComponent:@"playlists.dat"];
}

- (NSString *)playlistTracksCachePath:(NSString *)playlistId {
    NSString *safe = [[playlistId stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
                      stringByReplacingOccurrencesOfString:@":" withString:@"_"];
    return [self.cacheDir stringByAppendingPathComponent:[NSString stringWithFormat:@"playlist_%@.dat", safe]];
}

- (NSArray *)cachedPlaylists {
    NSArray *saved = [NSKeyedUnarchiver unarchiveObjectWithFile:[self playlistsCachePath]];
    return [saved isKindOfClass:[NSArray class]] ? saved : @[];
}

- (NSArray *)cachedTracksForPlaylistId:(NSString *)playlistId {
    if (playlistId.length == 0) return @[];
    NSArray *saved = [NSKeyedUnarchiver unarchiveObjectWithFile:[self playlistTracksCachePath:playlistId]];
    return [saved isKindOfClass:[NSArray class]] ? saved : @[];
}

- (void)fetchPlaylistsWithCompletion:(void (^)(NSArray *playlists, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?IncludeItemTypes=Playlist&Recursive=true&SortBy=SortName&SortOrder=Ascending&Fields=ChildCount",
                      [self percentEncode:userId]];
    NSURLRequest *req = [self requestWithMethod:@"GET" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:YES completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *items = [json isKindOfClass:[NSDictionary class]] ? json[@"Items"] : nil;
        NSMutableArray *result = [NSMutableArray array];
        if ([items isKindOfClass:[NSArray class]]) {
            for (NSDictionary *dict in items) {
                JTPlaylist *pl = [JTPlaylist playlistFromJSON:dict];
                if (pl) [result addObject:pl];
            }
        }
        [NSKeyedArchiver archiveRootObject:result toFile:[self playlistsCachePath]];
        if (completion) completion(result, nil);
    }];
}

- (void)fetchTracksForPlaylistId:(NSString *)playlistId
                      completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Playlists/%@/Items?UserId=%@&Fields=MediaSources",
                      [self percentEncode:playlistId], [self percentEncode:userId]];
    [self fetchTracksWithPath:path completion:^(NSArray *tracks, NSError *error) {
        if (!error && tracks) {
            [NSKeyedArchiver archiveRootObject:tracks toFile:[self playlistTracksCachePath:playlistId]];
        }
        if (completion) completion(tracks, error);
    }];
}

- (void)createPlaylistWithName:(NSString *)name
                      trackIds:(NSArray *)trackIds
                    completion:(void (^)(JTPlaylist *playlist, NSError *error))completion {
    [self createPlaylistWithName:name isPublic:NO trackIds:trackIds completion:completion];
}

- (void)createPlaylistWithName:(NSString *)name
                      isPublic:(BOOL)isPublic
                      trackIds:(NSArray *)trackIds
                    completion:(void (^)(JTPlaylist *playlist, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSMutableDictionary *body = [NSMutableDictionary dictionaryWithDictionary:@{
        @"Name": name ?: @"New Playlist",
        @"UserId": userId ?: @"",
        @"MediaType": @"Audio",
        @"IsPublic": @(isPublic)
    }];
    if (trackIds.count > 0) {
        body[@"Ids"] = trackIds;
    }

    NSURLRequest *req = [self requestWithMethod:@"POST" path:@"/Playlists" baseURL:nil jsonBody:body];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        JTPlaylist *pl = [[JTPlaylist alloc] init];
        if ([json isKindOfClass:[NSDictionary class]]) {
            pl.itemId = json[@"Id"] ?: @"";
            pl.name = name;
            pl.isPublic = isPublic;
            pl.trackCount = trackIds.count;
        }
        if (completion) completion(pl, nil);
    }];
}

- (void)renamePlaylistId:(NSString *)playlistId
                 newName:(NSString *)newName
              completion:(void (^)(BOOL success, NSError *error))completion {
    if (playlistId.length == 0 || newName.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/Playlists/%@", [self percentEncode:playlistId]];
    NSDictionary *body = @{ @"Name": newName };
    NSURLRequest *req = [self requestWithMethod:@"POST" path:path baseURL:nil jsonBody:body];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (completion) completion(error == nil, error);
    }];
}

- (void)addTrackIds:(NSArray *)trackIds
       toPlaylistId:(NSString *)playlistId
         completion:(void (^)(BOOL success, NSError *error))completion {
    if (trackIds.count == 0 || playlistId.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *joinedIds = [trackIds componentsJoinedByString:@","];
    NSString *path = [NSString stringWithFormat:@"/Playlists/%@/Items?ids=%@&userId=%@",
                      [self percentEncode:playlistId],
                      [self percentEncode:joinedIds],
                      [self percentEncode:userId]];
    NSURLRequest *req = [self requestWithMethod:@"POST" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (completion) completion(error == nil, error);
    }];
}

- (void)removeEntryIds:(NSArray *)entryIds
        fromPlaylistId:(NSString *)playlistId
            completion:(void (^)(BOOL success, NSError *error))completion {
    if (entryIds.count == 0 || playlistId.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    NSString *joinedIds = [entryIds componentsJoinedByString:@","];
    NSString *path = [NSString stringWithFormat:@"/Playlists/%@/Items?EntryIds=%@",
                      [self percentEncode:playlistId],
                      [self percentEncode:joinedIds]];
    NSURLRequest *req = [self requestWithMethod:@"DELETE" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (completion) completion(error == nil, error);
    }];
}

- (void)movePlaylistItemId:(NSString *)playlistItemId
              inPlaylistId:(NSString *)playlistId
                   toIndex:(NSInteger)newIndex
                completion:(void (^)(BOOL success, NSError *error))completion {
    if (playlistItemId.length == 0 || playlistId.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/Playlists/%@/Items/%@/Move/%ld",
                      [self percentEncode:playlistId],
                      [self percentEncode:playlistItemId],
                      (long)MAX(0, newIndex)];
    NSURLRequest *req = [self requestWithMethod:@"POST" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (completion) completion(error == nil, error);
    }];
}

#pragma mark - Local Playlists

- (NSString *)localPlaylistsPath {
    NSArray *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return [[docs objectAtIndex:0] stringByAppendingPathComponent:@"local_playlists.dat"];
}

- (NSMutableDictionary *)loadLocalPlaylistsStore {
    NSDictionary *raw = [NSKeyedUnarchiver unarchiveObjectWithFile:[self localPlaylistsPath]];
    if ([raw isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *store = [NSMutableDictionary dictionary];
        store[@"playlists"] = [raw[@"playlists"] mutableCopy] ?: [NSMutableArray array];
        store[@"tracks"] = [raw[@"tracks"] mutableCopy] ?: [NSMutableDictionary dictionary];
        return store;
    }
    return [NSMutableDictionary dictionaryWithDictionary:@{
        @"playlists": [NSMutableArray array],
        @"tracks": [NSMutableDictionary dictionary]
    }];
}

- (void)saveLocalPlaylistsStore:(NSDictionary *)store {
    [NSKeyedArchiver archiveRootObject:store toFile:[self localPlaylistsPath]];
}

- (NSArray *)localPlaylists {
    @synchronized (self) {
        NSDictionary *store = [self loadLocalPlaylistsStore];
        return [store[@"playlists"] copy] ?: @[];
    }
}

- (JTPlaylist *)createLocalPlaylistWithName:(NSString *)name tracks:(NSArray *)tracks {
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        NSMutableArray *list = store[@"playlists"];
        NSMutableDictionary *tracksMap = store[@"tracks"];

        JTPlaylist *pl = [[JTPlaylist alloc] init];
        pl.itemId = [NSString stringWithFormat:@"local-%@", [[NSUUID UUID] UUIDString]];
        pl.name = name.length > 0 ? name : @"Local Playlist";
        pl.isLocal = YES;
        pl.trackCount = tracks.count;

        [list addObject:pl];
        tracksMap[pl.itemId] = [tracks mutableCopy] ?: [NSMutableArray array];
        [self saveLocalPlaylistsStore:store];
        return pl;
    }
}

- (void)renameLocalPlaylistId:(NSString *)playlistId newName:(NSString *)newName {
    if (playlistId.length == 0 || newName.length == 0) return;
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        for (JTPlaylist *pl in store[@"playlists"]) {
            if ([pl.itemId isEqualToString:playlistId]) {
                pl.name = newName;
                break;
            }
        }
        [self saveLocalPlaylistsStore:store];
    }
}

- (void)deleteLocalPlaylistId:(NSString *)playlistId {
    if (playlistId.length == 0) return;
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        NSMutableArray *list = store[@"playlists"];
        for (NSInteger i = (NSInteger)list.count - 1; i >= 0; i--) {
            JTPlaylist *pl = list[i];
            if ([pl.itemId isEqualToString:playlistId]) {
                [list removeObjectAtIndex:i];
            }
        }
        [store[@"tracks"] removeObjectForKey:playlistId];
        [self saveLocalPlaylistsStore:store];
    }
}

- (NSArray *)tracksForLocalPlaylistId:(NSString *)playlistId {
    if (playlistId.length == 0) return @[];
    @synchronized (self) {
        NSDictionary *store = [self loadLocalPlaylistsStore];
        NSArray *arr = store[@"tracks"][playlistId];
        return [arr copy] ?: @[];
    }
}

- (void)addTracks:(NSArray *)tracks toLocalPlaylistId:(NSString *)playlistId {
    if (tracks.count == 0 || playlistId.length == 0) return;
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        NSMutableArray *arr = [store[@"tracks"][playlistId] mutableCopy] ?: [NSMutableArray array];
        [arr addObjectsFromArray:tracks];
        store[@"tracks"][playlistId] = arr;
        for (JTPlaylist *pl in store[@"playlists"]) {
            if ([pl.itemId isEqualToString:playlistId]) {
                pl.trackCount = arr.count;
                break;
            }
        }
        [self saveLocalPlaylistsStore:store];
    }
}

- (void)removeTrackAtIndex:(NSInteger)index fromLocalPlaylistId:(NSString *)playlistId {
    if (playlistId.length == 0) return;
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        NSMutableArray *arr = [store[@"tracks"][playlistId] mutableCopy];
        if (!arr || index < 0 || index >= (NSInteger)arr.count) return;
        [arr removeObjectAtIndex:index];
        store[@"tracks"][playlistId] = arr;
        for (JTPlaylist *pl in store[@"playlists"]) {
            if ([pl.itemId isEqualToString:playlistId]) {
                pl.trackCount = arr.count;
                break;
            }
        }
        [self saveLocalPlaylistsStore:store];
    }
}

- (void)moveTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex inLocalPlaylistId:(NSString *)playlistId {
    if (playlistId.length == 0) return;
    @synchronized (self) {
        NSMutableDictionary *store = [self loadLocalPlaylistsStore];
        NSMutableArray *arr = [store[@"tracks"][playlistId] mutableCopy];
        if (!arr || fromIndex < 0 || fromIndex >= (NSInteger)arr.count || toIndex < 0 || toIndex >= (NSInteger)arr.count) return;
        id item = arr[fromIndex];
        [arr removeObjectAtIndex:fromIndex];
        [arr insertObject:item atIndex:toIndex];
        store[@"tracks"][playlistId] = arr;
        [self saveLocalPlaylistsStore:store];
    }
}

#pragma mark - Favorites & Recommendations

- (void)setLocalFavorite:(BOOL)favorite forItemId:(NSString *)itemId {
    if (itemId.length == 0) return;
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSMutableSet *favs = [NSMutableSet setWithArray:[ud stringArrayForKey:@"JTLocalFavorites"] ?: @[]];
    if (favorite) {
        [favs addObject:itemId];
    } else {
        [favs removeObject:itemId];
    }
    [ud setObject:[favs allObjects] forKey:@"JTLocalFavorites"];
}

- (BOOL)isLocalFavoriteItemId:(NSString *)itemId {
    if (itemId.length == 0) return NO;
    NSArray *arr = [[NSUserDefaults standardUserDefaults] stringArrayForKey:@"JTLocalFavorites"];
    return [arr containsObject:itemId];
}

- (void)setFavorite:(BOOL)favorite
          forItemId:(NSString *)itemId
         completion:(void (^)(BOOL success, NSError *error))completion {
    if (itemId.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    [self setLocalFavorite:favorite forItemId:itemId];
    if ([JTSettings sharedSettings].offlineMode) {
        if (completion) completion(YES, nil);
        return;
    }
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:@"/Users/%@/FavoriteItems/%@",
                      [self percentEncode:userId], [self percentEncode:itemId]];
    NSURLRequest *req = [self requestWithMethod:(favorite ? @"POST" : @"DELETE") path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:NO completion:^(id json, NSInteger statusCode, NSError *error) {
        if (completion) completion(error == nil, error);
    }];
}

- (void)fetchFavoriteTracksWithCompletion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?IncludeItemTypes=Audio&Recursive=true&Filters=IsFavorite&SortBy=SortName&SortOrder=Ascending&Fields=MediaSources",
                      [self percentEncode:userId]];
    [self fetchTracksWithPath:path completion:completion];
}

- (void)fetchRecentlyPlayedTracksWithLimit:(NSInteger)limit completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?IncludeItemTypes=Audio&Recursive=true&Filters=IsPlayed&SortBy=DatePlayed&SortOrder=Descending&Fields=MediaSources&Limit=%ld",
                      [self percentEncode:userId], (long)(limit > 0 ? limit : 15)];
    [self fetchTracksWithPath:path completion:completion];
}

- (void)fetchMostPlayedTracksWithLimit:(NSInteger)limit completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?IncludeItemTypes=Audio&Recursive=true&Filters=IsPlayed&SortBy=PlayCount&SortOrder=Descending&Fields=MediaSources&Limit=%ld",
                      [self percentEncode:userId], (long)(limit > 0 ? limit : 15)];
    [self fetchTracksWithPath:path completion:completion];
}

- (void)fetchLatestAlbumsWithLimit:(NSInteger)limit completion:(void (^)(NSArray *albums, NSError *error))completion {
    NSString *userId = [JTSettings sharedSettings].userId;
    NSString *path = [NSString stringWithFormat:
                      @"/Users/%@/Items?IncludeItemTypes=MusicAlbum&Recursive=true&SortBy=DateCreated&SortOrder=Descending&Fields=PrimaryImageAspectRatio,ProductionYear&Limit=%ld",
                      [self percentEncode:userId], (long)(limit > 0 ? limit : 15)];
    NSURLRequest *req = [self requestWithMethod:@"GET" path:path baseURL:nil jsonBody:nil];
    [self performJSONRequest:req allowOfflineFallback:YES completion:^(id json, NSInteger statusCode, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *items = [json isKindOfClass:[NSDictionary class]] ? json[@"Items"] : nil;
        NSMutableArray *result = [NSMutableArray array];
        if ([items isKindOfClass:[NSArray class]]) {
            for (NSDictionary *dict in items) {
                JTAlbum *album = [JTAlbum albumFromJSON:dict];
                if (album) [result addObject:album];
            }
        }
        if (completion) completion(result, nil);
    }];
}

#pragma mark - Reachability

- (BOOL)isServerReachable {
    NSString *raw = [self normalizedBaseURL:[JTSettings sharedSettings].serverURL];
    NSURL *url = [NSURL URLWithString:raw];
    NSString *host = url.host;
    if (host.length == 0) return NO;

    SCNetworkReachabilityRef ref = SCNetworkReachabilityCreateWithName(NULL, [host UTF8String]);
    if (!ref) return NO;
    SCNetworkReachabilityFlags flags = 0;
    BOOL ok = SCNetworkReachabilityGetFlags(ref, &flags);
    CFRelease(ref);
    if (!ok) return NO;

    BOOL isReachable = (flags & kSCNetworkReachabilityFlagsReachable) != 0;
    BOOL needsConnection = (flags & kSCNetworkReachabilityFlagsConnectionRequired) != 0;
    return (isReachable && !needsConnection);
}

- (BOOL)detectAndUpdateOfflineMode {
    if ([JTSettings sharedSettings].offlineMode) return YES;
    if (![self isServerReachable]) {
        [JTSettings sharedSettings].offlineMode = YES;
        JTLogInfo(@"Offline", @"Network unreachable. Switched to Offline Mode.");
        return YES;
    }
    return NO;
}

#pragma mark - URL Builders & Storage Stats

- (NSURL *)streamURLForTrack:(JTTrack *)track {
    JTSettings *s = [JTSettings sharedSettings];
    NSString *base = [self normalizedBaseURL:s.serverURL];
    if (base.length == 0 || track.itemId.length == 0) return nil;

    BOOL shouldDirectPlay = NO;
    switch (s.streamingMode) {
        case JTStreamingModeDirectPlayOnly:
            shouldDirectPlay = YES;
            break;
        case JTStreamingModeAlwaysTranscode:
            shouldDirectPlay = NO;
            break;
        case JTStreamingModeAuto:
        default:
            shouldDirectPlay = [track isNativeIOS7AudioFormat];
            break;
    }

    NSString *tokenParam = [self percentEncode:s.accessToken];
    NSString *deviceParam = [self percentEncode:s.deviceId];

    if (shouldDirectPlay) {
        NSString *urlString = [NSString stringWithFormat:
                               @"%@/Audio/%@/stream?static=true&DeviceId=%@&api_key=%@",
                               base, [self percentEncode:track.itemId], deviceParam, tokenParam];
        return [NSURL URLWithString:urlString];
    } else {
        NSString *codec = [self percentEncode:s.transcodeCodec];
        NSString *urlString = [NSString stringWithFormat:
                               @"%@/Audio/%@/stream.%@?AudioCodec=%@&MaxStreamingBitrate=%ld&DeviceId=%@&api_key=%@",
                               base, [self percentEncode:track.itemId], codec, codec,
                               (long)s.transcodeBitrate, deviceParam, tokenParam];
        return [NSURL URLWithString:urlString];
    }
}

- (NSURL *)downloadURLForTrack:(JTTrack *)track {
    JTSettings *s = [JTSettings sharedSettings];
    NSString *base = [self normalizedBaseURL:s.serverURL];
    if (base.length == 0 || track.itemId.length == 0) return nil;

    NSString *tokenParam = [self percentEncode:s.accessToken];
    NSString *deviceParam = [self percentEncode:s.deviceId];

    if ([track isNativeIOS7AudioFormat] && s.streamingMode != JTStreamingModeAlwaysTranscode) {
        NSString *urlString = [NSString stringWithFormat:
                               @"%@/Audio/%@/stream?static=true&DeviceId=%@&api_key=%@",
                               base, [self percentEncode:track.itemId], deviceParam, tokenParam];
        return [NSURL URLWithString:urlString];
    }

    NSString *codec = [self percentEncode:s.transcodeCodec];
    NSString *urlString = [NSString stringWithFormat:
                           @"%@/Audio/%@/stream.%@?AudioCodec=%@&MaxStreamingBitrate=%ld&DeviceId=%@&api_key=%@",
                           base, [self percentEncode:track.itemId], codec, codec,
                           (long)s.transcodeBitrate, deviceParam, tokenParam];
    return [NSURL URLWithString:urlString];
}

- (NSURL *)artworkURLForItemId:(NSString *)itemId maxWidth:(NSInteger)maxWidth {
    JTSettings *s = [JTSettings sharedSettings];
    if (!s.showAlbumArt || itemId.length == 0 || s.serverURL.length == 0) {
        return nil;
    }
    NSString *base = [self normalizedBaseURL:s.serverURL];
    NSString *urlString = [NSString stringWithFormat:
                           @"%@/Items/%@/Images/Primary?maxWidth=%ld&quality=85",
                           base, [self percentEncode:itemId], (long)(maxWidth > 0 ? maxWidth : 300)];
    return [NSURL URLWithString:urlString];
}

- (NSString *)formattedMetadataCacheSize {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.cacheDir error:nil];
    unsigned long long bytes = 0;
    for (NSString *f in files) {
        NSDictionary *attrs = [fm attributesOfItemAtPath:[self.cacheDir stringByAppendingPathComponent:f] error:nil];
        bytes += [attrs fileSize];
    }
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
}

- (void)clearMetadataCache {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.cacheDir error:nil];
    for (NSString *f in files) {
        [fm removeItemAtPath:[self.cacheDir stringByAppendingPathComponent:f] error:nil];
    }
}

@end
