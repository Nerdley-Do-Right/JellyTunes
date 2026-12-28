#import "JTPlaylist.h"

@implementation JTPlaylist

+ (instancetype)playlistFromJSON:(NSDictionary *)json {
    if (![json isKindOfClass:[NSDictionary class]]) {
        return nil;
    }

    JTPlaylist *playlist = [[JTPlaylist alloc] init];
    playlist.itemId = [json[@"Id"] isKindOfClass:[NSString class]] ? json[@"Id"] : @"";
    playlist.name = [json[@"Name"] isKindOfClass:[NSString class]] ? json[@"Name"] : @"Untitled Playlist";

    if ([json[@"ChildCount"] respondsToSelector:@selector(integerValue)]) {
        playlist.trackCount = [json[@"ChildCount"] integerValue];
    }
    if ([json[@"RunTimeTicks"] respondsToSelector:@selector(doubleValue)]) {
        playlist.durationSeconds = [json[@"RunTimeTicks"] doubleValue] / 10000000.0;
    }

    NSDictionary *imageTags = json[@"ImageTags"];
    if ([imageTags isKindOfClass:[NSDictionary class]] && [imageTags[@"Primary"] isKindOfClass:[NSString class]]) {
        playlist.imageTag = imageTags[@"Primary"];
    }

    return playlist;
}

#pragma mark - NSCoding

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:self.itemId forKey:@"itemId"];
    [coder encodeObject:self.name forKey:@"name"];
    [coder encodeObject:self.imageTag forKey:@"imageTag"];
    [coder encodeInteger:self.trackCount forKey:@"trackCount"];
    [coder encodeDouble:self.durationSeconds forKey:@"durationSeconds"];
    [coder encodeBool:self.isLocal forKey:@"isLocal"];
    [coder encodeBool:self.isPublic forKey:@"isPublic"];
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super init];
    if (self) {
        _itemId = [coder decodeObjectForKey:@"itemId"];
        _name = [coder decodeObjectForKey:@"name"];
        _imageTag = [coder decodeObjectForKey:@"imageTag"];
        _trackCount = [coder decodeIntegerForKey:@"trackCount"];
        _durationSeconds = [coder decodeDoubleForKey:@"durationSeconds"];
        _isLocal = [coder decodeBoolForKey:@"isLocal"];
        _isPublic = [coder decodeBoolForKey:@"isPublic"];
    }
    return self;
}

@end
