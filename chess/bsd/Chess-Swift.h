// pearOS: replacement for the generated Chess-Swift.h on FreeBSD (no swiftc there).  It declares the Objective-C API
// that the SharePlay part of Apple's Chess (MBCSharePlay*.swift) exports, with the same class and selector names.
// Implementation: MBCSharePlayStub.m (SharePlay / GroupActivities do not exist on pearOS: nobody is ever "connected").
// BSD-2-Clause.
#import <Foundation/Foundation.h>

@interface StartSelectionMessage : NSObject
@property (nonatomic) unsigned char square;
@end

@interface EndSelectionMessage : NSObject
@property (nonatomic) unsigned char square;
@property (nonatomic) BOOL animate;
@end

@interface SharePlaySettingsMessage : NSObject
@property (nonatomic) BOOL isPlayer;
@property (nonatomic) BOOL disconnecting;
@end

@interface SharePlayBoardStateMessage : NSObject
@property (nonatomic, copy) NSString *fen;
@property (nonatomic, copy) NSString *holding;
@property (nonatomic, copy) NSString *moves;
@property (nonatomic) int32_t numMoves;
- (instancetype)initWithFen:(NSString *)fen holding:(NSString *)holding moves:(NSString *)moves numMoves:(int32_t)numMoves;
@end

@protocol MBCSharePlayManagerBoardWindowDelegate <NSObject>
- (void)connectedToSharePlaySessionWithNumParticipants:(NSInteger)numParticipants;
- (void)receivedStartSelectionMessageWithMessage:(StartSelectionMessage *)message;
- (void)receivedEndSelectionMessageWithMessage:(EndSelectionMessage *)message;
- (void)sendNotificationForGameEnded;
- (SharePlayBoardStateMessage *)createBoardStateMessage;
- (void)receivedBoardStateMessageWithFen:(NSString *)fen moves:(NSString *)moves holding:(NSString *)holding;
- (void)sessionDidEnd;
- (void)receivedTakeBackMessage;
@end

@protocol MBCSharePlayConnectionDelegate <NSObject>
- (void)sharePlayConnectionEstablished;
- (void)sharePlayDidDisconnectSessionWithMessage:(SharePlaySettingsMessage *)message;
@end

@interface MBCSharePlayManager : NSObject
@property (nonatomic, assign) id<MBCSharePlayManagerBoardWindowDelegate> boardWindowDelegate;	// weak in the Swift original; assign so that manual reference counting can synthesize it
@property (nonatomic, assign) id<MBCSharePlayConnectionDelegate> connectionDelegate;
@property (nonatomic) BOOL connected;
@property (nonatomic) NSInteger totalMoves;
+ (MBCSharePlayManager *)sharedInstance;
- (instancetype)init;
- (void)leaveSession;
- (void)startSharingWithCompletionHandler:(void (^)(void))completionHandler;
- (void)configureSharePlaySessionWithCompletionHandler:(void (^)(void))completionHandler;
- (void)assignPlayerRole;
- (void)sendStartSelectionMessageWithMessage:(StartSelectionMessage *)message;
- (void)sendEndSelectionMessageWithMessage:(EndSelectionMessage *)message;
- (void)sendTakeBackMessage;
@end
