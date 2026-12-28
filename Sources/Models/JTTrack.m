#import "JTTrack.h"

@implementation JTTrack

+ (instancetype)trackFromJSON:(NSDictionary *)json {

    if (![json isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    JTTrack *track = [[JTTrack alloc] init];
    track.itemId = [json[@"Id"] isKindOfClass:[NSString class]] ? json[@"Id"] : @"";
    track.title = [json[@"Name"] isKindOfClass:[NSString class]] ? json[@"Name"] : @"Unknown Track";
    track.album = [json[@"Album"] isKindOfClass:[NSString class]] ? json[@"Album"] : @"Unknown Album";
    track.albumId = [json[@"AlbumId"] isKindOfClass:[NSString class]] ? json[@"AlbumId"] : nil;
    track.playlistItemId = [json[@"PlaylistItemId"] isKindOfClass:[NSString class]] ? json[@"PlaylistItemId"] : nil;

    NSArray *artists = json[@"Artists"];
    if ([artists isKindOfClass:[NSArray class]] && artists.count > 0) {
        track.artist = [artists componentsJoinedByString:@", "];
    } else if ([json[@"AlbumArtist"] isKindOfClass:[NSString class]]) {
        track.artist = json[@"AlbumArtist"];
    } else {
        track.artist = @"Unknown Artist";
    }

    NSArray *artistItems = json[@"ArtistItems"];
    if ([artistItems isKindOfClass:[NSArray class]] && artistItems.count > 0) {
        NSDictionary *firstArtist = artistItems[0];
        if ([firstArtist isKindOfClass:[NSDictionary class]] && [firstArtist[@"Id"] isKindOfClass:[NSString class]]) {
            track.artistId = firstArtist[@"Id"];
        }
    }

    // 10,000,000 ticks per second
    if ([json[@"RunTimeTicks"] respondsToSelector:@selector(doubleValue)]) {
        track.durationSeconds = [json[@"RunTimeTicks"] doubleValue] / 10000000.0;
    }

    if ([json[@"IndexNumber"] respondsToSelector:@selector(integerValue)]) {
        track.trackNumber = [json[@"IndexNumber"] integerValue];
    }
    if ([json[@"ParentIndexNumber"] respondsToSelector:@selector(integerValue)]) {
        track.discNumber = [json[@"ParentIndexNumber"] integerValue];
    }

    track.container = [json[@"Container"] isKindOfClass:[NSString class]] ? [json[@"Container"] lowercaseString] : @"";
    NSArray *mediaSources = json[@"MediaSources"];
    if ([mediaSources isKindOfClass:[NSArray class]] && mediaSources.count > 0) {
        NSDictionary *source = mediaSources[0];
        if ([source[@"Container"] isKindOfClass:[NSString class]]) {
            track.container = [source[@"Container"] lowercaseString];
        }
        if ([source[@"Bitrate"] respondsToSelector:@selector(integerValue)]) {
            track.bitrate = [source[@"Bitrate"] integerValue];
        }
        NSArray *streams = source[@"MediaStreams"];
        if ([streams isKindOfClass:[NSArray class]]) {
            for (NSDictionary *stream in streams) {
                if ([stream[@"Type"] isEqualToString:@"Audio"] && [stream[@"Codec"] isKindOfClass:[NSString class]]) {
                    track.audioCodec = [stream[@"Codec"] lowercaseString];
                    break;
                }
            }
        }
    }

    NSDictionary *imageTags = json[@"ImageTags"];
    if ([imageTags isKindOfClass:[NSDictionary class]] && [imageTags[@"Primary"] isKindOfClass:[NSString class]]) {
        track.imageTag = imageTags[@"Primary"];
    } else if ([json[@"AlbumPrimaryImageTag"] isKindOfClass:[NSString class]]) {
        track.imageTag = json[@"AlbumPrimaryImageTag"];
    }

    NSDictionary *userData = json[@"UserData"];
    if ([userData isKindOfClass:[NSDictionary class]] && [userData[@"IsFavorite"] respondsToSelector:@selector(boolValue)]) {
        track.isFavorite = [userData[@"IsFavorite"] boolValue];
    }

    return track;
}

- (NSString *)formattedDuration {
    NSInteger total = (NSInteger)MAX(0, round(self.durationSeconds));
    NSInteger hours = total / 3600;
    NSInteger mins = (total % 3600) / 60;
    NSInteger secs = total % 60;
    if (hours > 0) {
        return [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)hours, (long)mins, (long)secs];
    }
    return [NSString stringWithFormat:@"%ld:%02ld", (long)mins, (long)secs];
}

- (BOOL)isNativeIOS7AudioFormat {
    NSSet *nativeContainers = [NSSet setWithObjects:@"mp3", @"m4a", @"mp4", @"aac", @"wav", @"aiff", @"aif", @"caf", nil];
    NSSet *unsupportedCodecs = [NSSet setWithObjects:@"flac", @"vorbis", @"opus", @"ogg", @"wma", @"wmav2", @"dsd", nil];

    if (self.audioCodec.length > 0 && [unsupportedCodecs containsObject:self.audioCodec]) {
        return NO;
    }
    if (self.container.length > 0) {

        NSArray *parts = [self.container componentsSeparatedByString:@","];
        for (NSString *part in parts) {
            NSString *trimmed = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if ([nativeContainers containsObject:trimmed]) {
                return YES;
            }
        }
        return NO;
    }

    return YES;
}

- (NSString *)artworkItemId {
    return (self.albumId.length > 0) ? self.albumId : self.itemId;
}

#pragma mark - NSCoding

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:self.itemId forKey:@"itemId"];
    [coder encodeObject:self.title forKey:@"title"];
    [coder encodeObject:self.artist forKey:@"artist"];
    [coder encodeObject:self.album forKey:@"album"];
    [coder encodeObject:self.albumId forKey:@"albumId"];
    [coder encodeObject:self.artistId forKey:@"artistId"];
    [coder encodeObject:self.imageTag forKey:@"imageTag"];
    [coder encodeObject:self.container forKey:@"container"];
    [coder encodeObject:self.audioCodec forKey:@"audioCodec"];
    [coder encodeObject:self.playlistItemId forKey:@"playlistItemId"];
    [coder encodeDouble:self.durationSeconds forKey:@"durationSeconds"];
    [coder encodeInteger:self.trackNumber forKey:@"trackNumber"];
    [coder encodeInteger:self.discNumber forKey:@"discNumber"];
    [coder encodeInteger:self.bitrate forKey:@"bitrate"];
    [coder encodeBool:self.isFavorite forKey:@"isFavorite"];
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _itemId = [coder decodeObjectForKey:@"itemId"];
        _title = [coder decodeObjectForKey:@"title"];
        _artist = [coder decodeObjectForKey:@"artist"];
        _album = [coder decodeObjectForKey:@"album"];
        _albumId = [coder decodeObjectForKey:@"albumId"];
        _artistId = [coder decodeObjectForKey:@"artistId"];
        _imageTag = [coder decodeObjectForKey:@"imageTag"];
        _container = [coder decodeObjectForKey:@"container"];
        _audioCodec = [coder decodeObjectForKey:@"audioCodec"];
        _playlistItemId = [coder decodeObjectForKey:@"playlistItemId"];
        _durationSeconds = [coder decodeDoubleForKey:@"durationSeconds"];
        _trackNumber = [coder decodeIntegerForKey:@"trackNumber"];
        _discNumber = [coder decodeIntegerForKey:@"discNumber"];
        _bitrate = [coder decodeIntegerForKey:@"bitrate"];
        _isFavorite = [coder decodeBoolForKey:@"isFavorite"];
    }
    return self;
}

@end
