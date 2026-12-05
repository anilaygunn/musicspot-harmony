import { Di } from '../../../di/Container';
import { Conversation } from '../../../model/Message';
import { FriendRequest, User } from '../../../model/User';
import { AppState } from '../../../viewmodel/AppState';
import { PeopleViewModel } from '../../../viewmodel/PeopleViewModel';
import { PersonIdentity } from '../../component/PersonIdentity';
import { BSColor, BSRadius, BSText } from '../../theme/Theme';
import { ChatScreen } from '../messages/ChatScreen';
import { ProfileRoute, ProfileScreen } from '../profile/ProfileScreen';

const SEG_FIND: number = 0;
const SEG_REQUESTS: number = 1;
const SEG_FRIENDS: number = 2;

const CHAT_ROUTE: string = 'chat';
const PROFILE_ROUTE: string = 'profile';

/** Find people, answer requests, and the friend list. */
@ComponentV2
export struct PeopleScreen {
  @Require @Param appState: AppState;
  /** Lets the shell hide the tab bar while a chat is open. */
  @Event onInChatChange: (inChat: boolean) => void = () => {
  };

  @Local vm: PeopleViewModel = Di.get().newPeopleViewModel();
  @Local segment: number = SEG_FIND;
  @Local conversation: Conversation | null = null;
  @Local profileUserId: string | null = null;
  @Local refreshing: boolean = false;
  /** Mirror for the search box: clearSearch() empties the query itself. */
  @Local query: string = '';
  private stack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.loadFriends();
    this.vm.loadRequests();
  }

  aboutToDisappear(): void {
    this.vm.dispose();
  }

  /** Each segment refreshes what it is about to show. */
  @Monitor('segment')
  onSegmentChange(): void {
    if (this.segment === SEG_REQUESTS) {
      this.vm.loadRequests();
    } else if (this.segment === SEG_FRIENDS) {
      this.vm.loadFriends();
    }
  }

  @Monitor('vm.searchQuery')
  onQueryChanged(): void {
    if (this.query !== this.vm.searchQuery) {
      this.query = this.vm.searchQuery;
    }
  }

  /**
   * The monitors only ever push. Going back is always one pop, done by
   * whichever side triggered it — the header chevron pops explicitly, and the
   * system back lets NavDestination pop while onBackPressed clears the state.
   * Clearing the stack here too would pop twice.
   */
  @Monitor('conversation')
  onConversationChange(): void {
    const open: boolean = this.conversation !== null;
    if (open) {
      this.stack.pushPathByName(CHAT_ROUTE, null);
    }
    this.onInChatChange(open);
  }

  @Monitor('profileUserId')
  onProfileChange(): void {
    if (this.profileUserId !== null) {
      this.stack.pushPathByName(PROFILE_ROUTE, null);
    }
  }

  private async openConversation(userId: string): Promise<void> {
    try {
      this.conversation = await this.vm.startConversation(userId);
    } catch (err) {
      // startConversation already surfaces nothing on iOS either.
    }
  }

  @Builder
  destination(name: string) {
    NavDestination() {
      if (name === CHAT_ROUTE && this.conversation !== null) {
        ChatScreen({
          conversation: this.conversation,
          appState: this.appState,
          onBack: () => {
            this.stack.pop();
            this.conversation = null;
          }
        })
      } else if (name === PROFILE_ROUTE && this.profileUserId !== null) {
        ProfileScreen({
          userId: this.profileUserId,
          appState: this.appState,
          onOpenChat: (conversation: Conversation) => {
            this.conversation = conversation;
          },
          onOpenRoute: (route: ProfileRoute) => {
            // Someone else's profile only offers block / unblock, which
            // needs no navigation.
          }
        })
      }
    }
    .hideTitleBar(true)
    .backgroundColor(BSColor.bgPrimary)
    .onBackPressed((): boolean => {
      this.conversation = null;
      this.profileUserId = null;
      return false;
    })
  }

  build() {
    Navigation(this.stack) {
      Column() {
        Text($r('app.string.people_title'))
          .fontSize(BSText.title1.size)
          .fontWeight(BSText.title1.weight)
          .fontFamily(BSText.title1.family)
          .fontColor(BSColor.textPrimary)
          .width('100%')
          .textAlign(TextAlign.Start)
          .padding({ left: 20, right: 20, top: 12, bottom: 8 })

        // Segmented control — ArkUI has no built-in one, so this is three
        // tap targets inside a pill.
        Row() {
          this.segmentButton($r('app.string.people_find'), SEG_FIND, 0)
          this.segmentButton($r('app.string.people_requests'), SEG_REQUESTS,
            this.vm.friendRequests.length)
          this.segmentButton($r('app.string.people_friends'), SEG_FRIENDS, 0)
        }
        .width('100%')
        .padding(2)
        .margin({ left: 16, right: 16, bottom: 12 })
        .backgroundColor(BSColor.surface)
        .borderRadius(BSRadius.SM)

        Divider()
          .strokeWidth(1)
          .color(BSColor.hairline)

        if (this.segment === SEG_FIND) {
          this.findTab()
        } else if (this.segment === SEG_REQUESTS) {
          this.requestsTab()
        } else {
          this.friendsTab()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(BSColor.bgPrimary)
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.destination)
    .backgroundColor(BSColor.bgPrimary)
  }

  @Builder
  segmentButton(label: ResourceStr, value: number, badge: number) {
    Row({ space: 4 }) {
      Text(label)
        .fontSize(14)
        .fontWeight(this.segment === value ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.segment === value ? BSColor.textPrimary : BSColor.textSecondary)
      if (badge > 0) {
        Text(`${badge}`)
          .fontSize(BSText.micro.size)
          .fontWeight(BSText.micro.weight)
          .fontColor(BSColor.textInverse)
          .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          .backgroundColor(BSColor.danger)
          .borderRadius(BSRadius.PILL)
      }
    }
    .layoutWeight(1)
    .height(34)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.segment === value ? BSColor.surfaceElevated : Color.Transparent)
    .borderRadius(BSRadius.SM - 2)
    .onClick(() => {
      this.segment = value;
    })
  }

  // MARK: - Find people

  @Builder
  findTab() {
    Column() {
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(15)
          .fontColor([BSColor.textSecondary])
        TextInput({
          text: $$this.query,
          placeholder: $r('app.string.people_search_placeholder')
        })
          .fontSize(BSText.body.size)
          .fontColor(BSColor.textPrimary)
          .placeholderColor(BSColor.textTertiary)
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .padding(0)
          .layoutWeight(1)
          .onChange((value: string) => {
            this.vm.searchQuery = value;
            this.vm.search();
          })
        if (this.query.length > 0) {
          SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
            .fontSize(16)
            .fontColor([BSColor.textSecondary])
            .onClick(() => {
              this.vm.clearSearch();
            })
        }
      }
      .width('100%')
      .height(46)
      .padding({ left: 14, right: 14 })
      .backgroundColor(BSColor.surface)
      .borderRadius(BSRadius.PILL)
      .margin({ left: 16, right: 16, top: 12, bottom: 12 })

      if (this.vm.isSearching) {
        this.centredSpinner()
      } else if (this.vm.searchResults.length > 0) {
        List() {
          ForEach(this.vm.searchResults, (user: User) => {
            ListItem() {
              this.searchRow(user)
            }
          }, (user: User) => user.id)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      } else if (this.query.length > 0) {
        this.emptyState($r('sys.symbol.person'), $r('app.string.people_no_users'), undefined)
      } else {
        this.emptyState($r('sys.symbol.magnifyingglass'), $r('app.string.people_find_friends'),
          $r('app.string.people_find_friends_body'))
      }
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  searchRow(user: User) {
    Row({ space: 12 }) {
      PersonIdentity({
        displayName: user.displayName,
        username: user.username,
        imageUrl: user.profileImageURL,
        onTap: () => {
          this.profileUserId = user.id;
        }
      })

      // Nothing to do about yourself.
      if (user.id !== this.appState.currentUser?.id) {
        if (user.friendStatus === 'friends') {
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(13)
              .fontColor([BSColor.textSecondary])
            Text($r('app.string.people_friend_label'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(BSColor.textSecondary)
          }
        } else if (user.friendStatus === 'request_sent') {
          Text($r('app.string.profile_request_sent'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(BSColor.textSecondary)
        } else {
          SymbolGlyph($r('sys.symbol.person_badge_plus'))
            .fontSize(20)
            .fontColor([BSColor.accent])
            .onClick(() => {
              this.vm.sendRequest(user.id);
            })
        }
      }
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  // MARK: - Requests

  @Builder
  requestsTab() {
    if (this.vm.isLoadingRequests && this.vm.friendRequests.length === 0) {
      this.centredSpinner()
    } else if (this.vm.friendRequests.length === 0) {
      this.emptyState($r('sys.symbol.person_badge_plus'), $r('app.string.people_no_requests'),
        $r('app.string.people_no_requests_body'))
    } else {
      Refresh({ refreshing: $$this.refreshing }) {
        List() {
          ForEach(this.vm.friendRequests, (request: FriendRequest) => {
            ListItem() {
              this.requestRow(request)
            }
          }, (request: FriendRequest) => request.id)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
      .layoutWeight(1)
      .onRefreshing(() => {
        this.refreshRequests();
      })
    }
  }

  @Builder
  requestRow(request: FriendRequest) {
    Row({ space: 12 }) {
      PersonIdentity({
        displayName: request.sender.displayName,
        username: request.sender.username,
        imageUrl: request.sender.profileImageURL,
        onTap: () => {
          this.profileUserId = request.sender.id;
        }
      })

      Row({ space: 10 }) {
        Stack() {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor([BSColor.textSecondary])
        }
        .width(36)
        .height(36)
        .backgroundColor(BSColor.surface)
        .borderRadius(18)
        .onClick(() => {
          this.vm.declineRequest(request);
        })

        Stack() {
          SymbolGlyph($r('sys.symbol.checkmark'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor([BSColor.textInverse])
        }
        .width(36)
        .height(36)
        .backgroundColor(BSColor.accent)
        .borderRadius(18)
        .onClick(() => {
          this.acceptRequest(request);
        })
      }
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  // MARK: - Friends

  @Builder
  friendsTab() {
    if (this.vm.isLoadingFriends && this.vm.friends.length === 0) {
      this.centredSpinner()
    } else if (this.vm.friends.length === 0) {
      this.emptyState($r('sys.symbol.person_2'), $r('app.string.people_no_friends'),
        $r('app.string.people_no_friends_body'))
    } else {
      Refresh({ refreshing: $$this.refreshing }) {
        List() {
          ForEach(this.vm.friends, (friend: User) => {
            ListItem() {
              Row({ space: 12 }) {
                PersonIdentity({
                  displayName: friend.displayName,
                  username: friend.username,
                  imageUrl: friend.profileImageURL,
                  onTap: () => {
                    this.profileUserId = friend.id;
                  }
                })
                SymbolGlyph($r('sys.symbol.message'))
                  .fontSize(20)
                  .fontColor([BSColor.accent])
                  .onClick(() => {
                    this.openConversation(friend.id);
                  })
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
            }
          }, (friend: User) => friend.id)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
      .layoutWeight(1)
      .onRefreshing(() => {
        this.refreshFriends();
      })
    }
  }

  // MARK: - Helpers

  private async acceptRequest(request: FriendRequest): Promise<void> {
    await this.vm.acceptRequest(request);
    // The accepted friend counts towards my own total right away.
    if (this.vm.errorMessage === null && this.appState.currentUser !== null) {
      this.appState.currentUser!.friendCount += 1;
    }
  }

  private async refreshRequests(): Promise<void> {
    await this.vm.loadRequests();
    this.refreshing = false;
  }

  private async refreshFriends(): Promise<void> {
    await this.vm.loadFriends();
    this.refreshing = false;
  }

  @Builder
  centredSpinner() {
    Column() {
      LoadingProgress()
        .width(32)
        .height(32)
        .color(BSColor.accent)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  emptyState(icon: Resource, title: ResourceStr, body: ResourceStr | undefined) {
    Column({ space: 12 }) {
      SymbolGlyph(icon)
        .fontSize(42)
        .fontColor([BSColor.textSecondary])
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(BSColor.textPrimary)
      if (body !== undefined) {
        Text(body)
          .fontSize(BSText.subhead.size)
          .fontWeight(BSText.subhead.weight)
          .fontColor(BSColor.textSecondary)
          .textAlign(TextAlign.Center)
          .padding({ left: 40, right: 40 })
      }
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }
}
