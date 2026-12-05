import { Conversation } from '../../../model/Message';
import { AppState } from '../../../viewmodel/AppState';
import { BSColor } from '../../theme/Theme';
import { ChatScreen } from '../messages/ChatScreen';
import { LegalDoc, LegalDocumentScreen } from '../legal/LegalDocumentScreen';
import { BlockedUsersScreen } from '../settings/BlockedUsersScreen';
import { ContactScreen } from '../settings/ContactScreen';
import { ProfileRoute, ProfileScreen } from './ProfileScreen';

const CHAT_ROUTE: string = 'chat';
const SETTINGS_ROUTE: string = 'settings';

/**
 * The profile tab's navigation host. ProfileScreen itself owns no stack, so it
 * can also be pushed from People; this wrapper is what the tab root needs.
 */
@ComponentV2
export struct ProfileTab {
  @Require @Param appState: AppState;
  @Event onInChatChange: (inChat: boolean) => void = () => {
  };

  @Local conversation: Conversation | null = null;
  @Local settingsRoute: ProfileRoute = ProfileRoute.BlockedUsers;
  private stack: NavPathStack = new NavPathStack();

  /** Pushes only; the pop belongs to whoever went back. */
  @Monitor('conversation')
  onConversationChange(): void {
    const open: boolean = this.conversation !== null;
    if (open) {
      this.stack.pushPathByName(CHAT_ROUTE, null);
    }
    this.onInChatChange(open);
  }

  private openRoute(route: ProfileRoute): void {
    this.settingsRoute = route;
    this.stack.pushPathByName(SETTINGS_ROUTE, null);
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
      } else if (name === SETTINGS_ROUTE) {
        if (this.settingsRoute === ProfileRoute.BlockedUsers) {
          BlockedUsersScreen({
            appState: this.appState,
            onBack: () => {
              this.stack.pop();
            }
          })
        } else if (this.settingsRoute === ProfileRoute.Contact) {
          ContactScreen({
            onBack: () => {
              this.stack.pop();
            }
          })
        } else {
          LegalDocumentScreen({
            document: this.settingsRoute === ProfileRoute.Privacy ? LegalDoc.Privacy : LegalDoc.Terms,
            onBack: () => {
              this.stack.pop();
            }
          })
        }
      }
    }
    .hideTitleBar(true)
    .backgroundColor(BSColor.bgPrimary)
    .onBackPressed((): boolean => {
      this.conversation = null;
      return false;
    })
  }

  build() {
    Navigation(this.stack) {
      ProfileScreen({
        userId: null,
        appState: this.appState,
        onOpenChat: (conversation: Conversation) => {
          this.conversation = conversation;
        },
        onOpenRoute: (route: ProfileRoute) => {
          this.openRoute(route);
        }
      })
    }
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .navDestination(this.destination)
    .backgroundColor(BSColor.bgPrimary)
  }
}
