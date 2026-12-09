import { HttpClient, IHttpClient } from '../core/net/HttpClient';
import { Haptics, IHaptics } from '../core/platform/Haptics';
import { IImageProcessor, ImageProcessor } from '../core/platform/ImageProcessor';
import { GeoPoint, ILocationService, LocationService } from '../core/platform/LocationService';
import { INotificationService, NotificationService } from '../core/platform/NotificationService';
import { IPhotoPicker, PhotoPicker } from '../core/platform/PhotoPicker';
import { IWebSocketService, WebSocketService } from '../core/net/WebSocketService';
import { IKeyValueStore, KeyValueStore } from '../core/storage/KeyValueStore';
import { ISecureStore, SecureStore } from '../core/storage/SecureStore';
import { AuthRepository } from '../repository/AuthRepository';
import { ConversationRepository } from '../repository/ConversationRepository';
import { DropRepository } from '../repository/DropRepository';
import { FriendRepository } from '../repository/FriendRepository';
import { LocationRepository } from '../repository/LocationRepository';
import { MusicRepository } from '../repository/MusicRepository';
import { ReportRepository } from '../repository/ReportRepository';
import { UserRepository } from '../repository/UserRepository';
import { AppState } from '../viewmodel/AppState';
import { AuthViewModel } from '../viewmodel/AuthViewModel';
import { ChatViewModel } from '../viewmodel/ChatViewModel';
import { FeedViewModel } from '../viewmodel/FeedViewModel';
import { MapViewModel } from '../viewmodel/MapViewModel';
import { MessagesViewModel } from '../viewmodel/MessagesViewModel';
import { OnboardingViewModel } from '../viewmodel/OnboardingViewModel';
import { PeopleViewModel } from '../viewmodel/PeopleViewModel';
import { ProfileViewModel } from '../viewmodel/ProfileViewModel';

/**
 * Replaceable pieces. Only the four platform-backed services are swappable —
 * they are the ones that touch Asset Store Kit, preferences and the network.
 * The repositories are pure mapping on top of IHttpClient, so a test fakes the
 * client and still exercises the real DTO mapping.
 */
export interface ContainerParts {
  secure?: ISecureStore;
  prefs?: IKeyValueStore;
  http?: IHttpClient;
  sockets?: IWebSocketService;
  locationService?: ILocationService;
  haptics?: IHaptics;
  images?: IImageProcessor;
  photos?: IPhotoPicker;
  notifications?: INotificationService;
}

/**
 * The object graph, built once. Nothing in the app reaches for a singleton of
 * its own: ViewModels take what they need through their constructors, and this
 * is the only place that decides which implementation they get.
 */
export class Container {
  readonly secure: ISecureStore;
  readonly prefs: IKeyValueStore;
  readonly http: IHttpClient;
  readonly sockets: IWebSocketService;
  readonly locationService: ILocationService;
  readonly haptics: IHaptics;
  readonly images: IImageProcessor;
  readonly photos: IPhotoPicker;
  readonly notifications: INotificationService;

  readonly auth: AuthRepository;
  readonly users: UserRepository;
  readonly music: MusicRepository;
  readonly drops: DropRepository;
  readonly friends: FriendRepository;
  readonly conversations: ConversationRepository;
  readonly location: LocationRepository;
  readonly reports: ReportRepository;

  /** The one piece of state shared by every screen. */
  readonly appState: AppState;

  /** Needs AppEnv.context to be set already (preferences open against it). */
  constructor(parts: ContainerParts = {}) {
    this.secure = parts.secure ?? new SecureStore();
    this.prefs = parts.prefs ?? new KeyValueStore();
    this.http = parts.http ?? new HttpClient(this.secure);
    this.sockets = parts.sockets ?? new WebSocketService(this.secure);
    this.locationService = parts.locationService ?? new LocationService();
    this.haptics = parts.haptics ?? new Haptics();
    this.images = parts.images ?? new ImageProcessor();
    this.photos = parts.photos ?? new PhotoPicker();
    this.notifications = parts.notifications ?? new NotificationService(this.prefs);

    // iOS wired this inside CLLocationManager's delegate; keeping it here lets
    // the location service stay unaware of the socket layer. The socket drops
    // the update unless the user is checked in.
    this.locationService.onChange = (point: GeoPoint) => {
      this.sockets.sendLocationUpdate(point.latitude, point.longitude);
    };

    this.auth = new AuthRepository(this.http);
    this.users = new UserRepository(this.http);
    this.music = new MusicRepository(this.http);
    this.drops = new DropRepository(this.http);
    this.friends = new FriendRepository(this.http);
    this.conversations = new ConversationRepository(this.http);
    this.location = new LocationRepository(this.http);
    this.reports = new ReportRepository(this.http);

    this.appState = new AppState(this.secure, this.prefs, this.users);
  }

  // MARK: - ViewModel factories
  //
  // A page cannot take constructor arguments, so it asks here instead of
  // reaching for the pieces itself. These are the only places that know what
  // each ViewModel depends on — change a dependency and only this file moves.

  newAuthViewModel(): AuthViewModel {
    return new AuthViewModel(this.auth);
  }

  newOnboardingViewModel(): OnboardingViewModel {
    return new OnboardingViewModel(this.users, this.music, this.prefs, this.images);
  }

  newMapViewModel(): MapViewModel {
    return new MapViewModel(this.drops, this.music, this.friends, this.location, this.users,
      this.sockets, this.locationService, this.haptics, this.images, this.prefs);
  }

  newFeedViewModel(): FeedViewModel {
    return new FeedViewModel(this.drops, this.friends, this.conversations, this.haptics);
  }

  newPeopleViewModel(): PeopleViewModel {
    return new PeopleViewModel(this.friends, this.users, this.conversations, this.appState);
  }

  newMessagesViewModel(): MessagesViewModel {
    return new MessagesViewModel(this.conversations, this.friends, this.prefs);
  }

  newChatViewModel(): ChatViewModel {
    return new ChatViewModel(this.conversations, this.sockets, this.haptics, this.prefs);
  }

  newProfileViewModel(): ProfileViewModel {
    return new ProfileViewModel(this.users, this.friends, this.conversations, this.music,
      this.prefs, this.images);
  }
}

/**
 * Entry point for the UI layer only. An ArkUI page cannot take constructor
 * arguments, so a page reads the container here and hands dependencies to its
 * ViewModel; no other layer calls Di.get().
 */
export class Di {
  private static container: Container | null = null;

  static install(container: Container): void {
    Di.container = container;
  }

  static get(): Container {
    if (Di.container === null) {
      throw new Error('Di.get() before EntryAbility installed the container');
    }
    return Di.container;
  }
}
