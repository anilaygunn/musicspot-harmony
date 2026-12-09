import { Di } from '../../../di/Container';
import { Drop } from '../../../model/Drop';
import { AppState } from '../../../viewmodel/AppState';
import { FeedViewModel } from '../../../viewmodel/FeedViewModel';
import { DropCard } from '../../component/DropCard';
import { BSColor, BSText } from '../../theme/Theme';
import { DropDetailSheet } from './DropDetailSheet';

@ComponentV2
export struct FeedScreen {
  @Require @Param appState: AppState;
  @Local vm: FeedViewModel = Di.get().newFeedViewModel();
  @Local refreshing: boolean = false;
  /** bindSheet needs a local flag; these two monitors keep it and the VM in step. */
  @Local showDetail: boolean = false;

  aboutToAppear(): void {
    if (this.vm.drops.length === 0) {
      this.vm.loadFeed();
    }
  }

  aboutToDisappear(): void {
    this.vm.dispose();
  }

  @Monitor('vm.showDropDetail')
  onViewModelSheet(): void {
    if (this.showDetail !== this.vm.showDropDetail) {
      this.showDetail = this.vm.showDropDetail;
    }
  }

  @Monitor('showDetail')
  onLocalSheet(): void {
    // Covers a swipe-down dismissal, which never reaches the ViewModel.
    if (!this.showDetail && this.vm.showDropDetail) {
      this.vm.showDropDetail = false;
    }
  }

  /** Blocked users disappear from the feed without a reload. */
  private visibleDrops(): Drop[] {
    return this.vm.drops.filter((drop: Drop) => !this.appState.blockedUserIds.has(drop.user.id));
  }

  private async refresh(): Promise<void> {
    await this.vm.loadFeed();
    this.refreshing = false;
  }

  @Builder
  detailSheet() {
    DropDetailSheet({
      vm: this.vm,
      appState: this.appState,
      onClose: () => {
        this.vm.showDropDetail = false;
      }
    })
  }

  build() {
    Column() {
      Text($r('app.string.feed_title'))
        .fontSize(BSText.title1.size)
        .fontWeight(BSText.title1.weight)
        .fontFamily(BSText.title1.family)
        .fontColor(BSColor.textPrimary)
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 20, right: 20, top: 12, bottom: 8 })

      if (this.vm.isLoading && this.vm.drops.length === 0) {
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(BSColor.accent)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.visibleDrops().length === 0) {
        this.emptyState()
      } else {
        Refresh({ refreshing: $$this.refreshing }) {
          List({ space: 12 }) {
            ForEach(this.visibleDrops(), (drop: Drop) => {
              ListItem() {
                DropCard({
                  drop: drop,
                  onLike: () => {
                    this.vm.toggleLike(drop);
                  },
                  onComment: () => {
                    this.vm.openDetail(drop);
                  },
                  onTap: () => {
                    this.vm.openDetail(drop);
                  },
                  // ponytail: navigates once ProfileScreen exists; opens the
                  // drop in the meantime so the tap is never dead.
                  onProfileTap: () => {
                    this.vm.openDetail(drop);
                  }
                })
              }
            }, (drop: Drop) => drop.id)

            if (this.vm.isLoadingMore) {
              ListItem() {
                LoadingProgress()
                  .width(28)
                  .height(28)
                  .color(BSColor.accent)
                  .margin(16)
              }
            }
          }
          .width('100%')
          .height('100%')
          .padding({ left: 20, right: 20, top: 12, bottom: 12 })
          .scrollBar(BarState.Off)
          .onReachEnd(() => {
            this.vm.loadMore();
          })
        }
        .layoutWeight(1)
        .onRefreshing(() => {
          this.refresh();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(BSColor.bgPrimary)
    .bindSheet($$this.showDetail, this.detailSheet(), {
      height: SheetSize.LARGE,
      dragBar: true,
      showClose: false
    })
  }

  @Builder
  emptyState() {
    Column({ space: 16 }) {
      SymbolGlyph($r('sys.symbol.waveform'))
        .fontSize(64)
        .fontColor([BSColor.accentSoft])
      Text($r('app.string.feed_empty_title'))
        .fontSize(BSText.title2.size)
        .fontWeight(BSText.title2.weight)
        .fontFamily(BSText.title2.family)
        .fontColor(BSColor.textPrimary)
      Text($r('app.string.feed_empty_body'))
        .fontSize(BSText.subhead.size)
        .fontWeight(BSText.subhead.weight)
        .fontColor(BSColor.textSecondary)
        .textAlign(TextAlign.Center)
        .padding({ left: 40, right: 40 })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }
}
