#import "JTSettings.h"

NSString * const JTSettingsDidChangeNotification = @"JTSettingsDidChangeNotification";
NSString * const JTThemeDidChangeNotification = @"JTThemeDidChangeNotification";

static NSString * const kKeyServerURL          = @"JTServerURL";
static NSString * const kKeyUsername           = @"JTUsername";
static NSString * const kKeyUserId             = @"JTUserId";
static NSString * const kKeyAccessToken        = @"JTAccessToken";
static NSString * const kKeyDeviceId           = @"JTDeviceId";
static NSString * const kKeyAllowUntrustedTLS  = @"JTAllowUntrustedHTTPS";
static NSString * const kKeyShowAlbumArt       = @"JTShowAlbumArt";
static NSString * const kKeyStreamingMode      = @"JTStreamingMode";
static NSString * const kKeyTranscodeCodec     = @"JTTranscodeCodec";
static NSString * const kKeyTranscodeBitrate   = @"JTTranscodeBitrate";
static NSString * const kKeyPreferDownloads    = @"JTPreferDownloadedFiles";
static NSString * const kKeyOfflineMode        = @"JTOfflineMode";
static NSString * const kKeyThemeIndex         = @"JTSelectedThemeIndex";

@implementation JTSettings

+ (instancetype)sharedSettings {
    static JTSettings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[JTSettings alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kKeyAllowUntrustedTLS : @YES,
            kKeyShowAlbumArt      : @YES,
            kKeyStreamingMode     : @(JTStreamingModeAuto),
            kKeyTranscodeCodec    : @"mp3",
            kKeyTranscodeBitrate  : @(256000),
            kKeyPreferDownloads   : @YES,
            kKeyOfflineMode       : @NO,
            kKeyThemeIndex        : @(0)
        }];
    }
    return self;
}

- (NSUserDefaults *)defaults {
    return [NSUserDefaults standardUserDefaults];
}

- (void)notifyChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:JTSettingsDidChangeNotification object:self];
}

#pragma mark - Account & Server

- (NSString *)serverURL {
    return [[self defaults] stringForKey:kKeyServerURL];
}

- (void)setServerURL:(NSString *)serverURL {
    [[self defaults] setObject:serverURL forKey:kKeyServerURL];
    [[self defaults] synchronize];
}

- (NSString *)username {
    return [[self defaults] stringForKey:kKeyUsername];
}

- (void)setUsername:(NSString *)username {
    [[self defaults] setObject:username forKey:kKeyUsername];
    [[self defaults] synchronize];
}

- (NSString *)userId {
    return [[self defaults] stringForKey:kKeyUserId];
}

- (void)setUserId:(NSString *)userId {
    [[self defaults] setObject:userId forKey:kKeyUserId];
    [[self defaults] synchronize];
}

- (NSString *)accessToken {
    return [[self defaults] stringForKey:kKeyAccessToken];
}

- (void)setAccessToken:(NSString *)accessToken {
    [[self defaults] setObject:accessToken forKey:kKeyAccessToken];
    [[self defaults] synchronize];
}

- (NSString *)deviceId {
    NSString *existing = [[self defaults] stringForKey:kKeyDeviceId];
    if (!existing || existing.length == 0) {
        existing = [[NSUUID UUID] UUIDString];
        [[self defaults] setObject:existing forKey:kKeyDeviceId];
        [[self defaults] synchronize];
    }
    return existing;
}

- (BOOL)isLoggedIn {
    return (self.serverURL.length > 0 && self.userId.length > 0 && self.accessToken.length > 0);
}

- (void)clearSession {
    [[self defaults] removeObjectForKey:kKeyUserId];
    [[self defaults] removeObjectForKey:kKeyAccessToken];
    [[self defaults] synchronize];
}

#pragma mark - Network & Security

- (BOOL)allowUntrustedHTTPS {
    return [[self defaults] boolForKey:kKeyAllowUntrustedTLS];
}

- (void)setAllowUntrustedHTTPS:(BOOL)allowUntrustedHTTPS {
    [[self defaults] setBool:allowUntrustedHTTPS forKey:kKeyAllowUntrustedTLS];
    [[self defaults] synchronize];
    [self notifyChange];
}

#pragma mark - Album Art

- (BOOL)showAlbumArt {
    return [[self defaults] boolForKey:kKeyShowAlbumArt];
}

- (void)setShowAlbumArt:(BOOL)showAlbumArt {
    [[self defaults] setBool:showAlbumArt forKey:kKeyShowAlbumArt];
    [[self defaults] synchronize];
    [self notifyChange];
}

#pragma mark - Streaming & Transcoding

- (JTStreamingMode)streamingMode {
    return (JTStreamingMode)[[self defaults] integerForKey:kKeyStreamingMode];
}

- (void)setStreamingMode:(JTStreamingMode)streamingMode {
    [[self defaults] setInteger:streamingMode forKey:kKeyStreamingMode];
    [[self defaults] synchronize];
    [self notifyChange];
}

- (NSString *)transcodeCodec {
    NSString *codec = [[self defaults] stringForKey:kKeyTranscodeCodec];
    return codec.length > 0 ? codec : @"mp3";
}

- (void)setTranscodeCodec:(NSString *)transcodeCodec {
    [[self defaults] setObject:transcodeCodec forKey:kKeyTranscodeCodec];
    [[self defaults] synchronize];
    [self notifyChange];
}

- (NSInteger)transcodeBitrate {
    NSInteger br = [[self defaults] integerForKey:kKeyTranscodeBitrate];
    return br > 0 ? br : 256000;
}

- (void)setTranscodeBitrate:(NSInteger)transcodeBitrate {
    [[self defaults] setInteger:transcodeBitrate forKey:kKeyTranscodeBitrate];
    [[self defaults] synchronize];
    [self notifyChange];
}

- (NSString *)streamingModeDescription {
    switch (self.streamingMode) {
        case JTStreamingModeAuto:
            return @"Auto (Direct + Transcode)";
        case JTStreamingModeDirectPlayOnly:
            return @"Direct Play Only";
        case JTStreamingModeAlwaysTranscode:
            return [NSString stringWithFormat:@"Transcode (%@ %ldk)",
                    [self.transcodeCodec uppercaseString], (long)(self.transcodeBitrate / 1000)];
    }
    return @"Auto";
}

#pragma mark - Offline & Downloads

- (BOOL)preferDownloadedFiles {
    return [[self defaults] boolForKey:kKeyPreferDownloads];
}

- (void)setPreferDownloadedFiles:(BOOL)preferDownloadedFiles {
    [[self defaults] setBool:preferDownloadedFiles forKey:kKeyPreferDownloads];
    [[self defaults] synchronize];
    [self notifyChange];
}

- (BOOL)offlineMode {
    return [[self defaults] boolForKey:kKeyOfflineMode];
}

- (void)setOfflineMode:(BOOL)offlineMode {
    [[self defaults] setBool:offlineMode forKey:kKeyOfflineMode];
    [[self defaults] synchronize];
    [self notifyChange];
}

#pragma mark - Appearance

- (NSInteger)selectedThemeIndex {
    return [[self defaults] integerForKey:kKeyThemeIndex];
}

- (void)setSelectedThemeIndex:(NSInteger)selectedThemeIndex {
    [[self defaults] setInteger:selectedThemeIndex forKey:kKeyThemeIndex];
    [[self defaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:JTThemeDidChangeNotification object:self];
}

@end
