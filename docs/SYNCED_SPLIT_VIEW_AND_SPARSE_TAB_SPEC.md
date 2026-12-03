# Collider — Synced Multi-Pane Split View, Sparse-Indexed Tab Control Room & visionOS Windowing Specification

## 1. Raw Specification Record (Verbatim)
> Are all the flutter inappwebbiew features implemented? Ad blocker, tabs, all that?   And are these opening in my app as a full screen? Or in a window, consistent with visionOS?
> You know which one is correct. So please make it so. 
>
> Split View:
> Can you sync the the two splits? Can you do more than 2 splits? 4? 
>
> I think it would be reveplitionary to include a toggle able sync/connect option that couples the two screens together. And vice versa. And with drag drop support. So with the screens in sync, the idea is that you have tabs within each screen around the control area (with resize button, x button, minimuze button, full screen button, etc.) . These tabs start off at just one by default, but you can add more. I think up to 10 is fine. These will function like views in a security control room. You can include preview in each tab by default to help users, or even better, the thumbnail view preview is the tab (you can rename and rearrange them and add or remove). Click on the tab and that window, say the bottom window, opens that view. Click on tab6 and tab 6s view fills the window. The content in the tabs is decided by the user. Long pressing and choosing open in new split window tab will open whatever item you selected into a tab that then takes focus or you can open in a background tab to keep your current focus view. So it works exactly like the web browser version. Just on a system level. 
>
> So back to the syncing of the split windows. If bottom has 7 tabs of specific content views populated, and your sync it with top tab, top tab goes to the same tab number you select, but opens up its loaded view, not the bottom window’s view. And vice versa. So if the top has only 4 tabs and they’re all news apps, and the bottom has 7 tabs and they’re all file browsers and web browsers and a document processor, then clicking on tab 2 will open up top window’s tab 2 in top window, and bottom window will open up tab 2 in bottom window. So top window will be looking at a news app and bottom window will be looking at a browser app. The advantage is, with drag and drop functionality, or even without, you get to organize your work ahead of time so you never get decoupled. If my tab 2’s are designed for saving and previewing assets from this news app, it’s great to have these tab 2s synced. Because now I can open the file immediately after downloading it right in the window below. I don’t have to switch apps to multitask either. Because these two windows are synced, whenever I go to do something else in another tab, it won’t decouple the tab 2s. If I press tab 7, which up window doesn’t have, then simply up window gets a non invasive tooltip/alert/prompt asking if you want to create a new tab 7 in top window. If it say yes, you get it. You don’t have to have tabs 5 , 6, to get 7. They are indexes. You can have any tab you want at any time. A single tab 3? Sure. 5 tabs, with blanks in between each? That’s fine. 
>
> The blank tab opens up to a chooser where you get to pick any of your apps or active windows, etc to load into that window. You can select from recent apps just like the recent apps function on iOS and Android, or you can choose the app or file or folder from search or browse. None of this is new functionality. It’s just porting over existing functionality to smooth out unnecessary pain points.  

## 2. Implementation Status (Collider crouton-alpha, 2026-11-23 audit)

### 2.1 Browser / InAppWebView (current reality)
- **Current stack:** `webview_flutter` + `webview_flutter_web` (`pubspec.yaml`) with platform frames in `lib/features/browser/web_frame_stub.dart` and `lib/features/browser/web_frame_web.dart`; browser UI in `lib/features/browser/screens/in_app_browser_sheet.dart`.
- **Present now:** bounded in-app browser window/sheet (not full-screen by default), basic tab strip/overview, address/search, reload, back/forward, share/copy, bookmarks/history/settings store (`browser_store.dart`), download/save hook, model-assigned tabs.
- **Not fully implemented as requested:** `flutter_inappwebview`/`flutter_browser_app` parity, native ad/content blocker rules, popup `onCreateWindow` interception to tabs, `IndexedStack`-kept live webview instances with thumbnail previews, incognito isolation, desktop mode toggle wired to UA/reload behavior, find-on-page, SSL cert viewer, `UserScript` injection points. Web target uses iframe/proxy constraints and cannot provide full native InAppWebView control.
- **visionOS rule:** Browser must open as a bounded centered glass work surface with perimeter wallpaper margins and window controls; never default to full-screen.

### 2.2 Split View Control Room (implemented as drop-in baseline)
- Added `lib/features/split_view/models/synced_split_controller.dart` and `lib/features/split_view/screens/synced_split_control_room.dart`.
- **2/3/4 split layouts:** 2 = top/bottom, 3 = left column two + right pane, 4 = 2x2 control room.
- **Sparse-indexed tabs #1..#10:** `Map<int, SplitTabSlot>` per pane; missing indexes allowed; add/remove/rename supported.
- **Bidirectional index-coupled sync:** selecting tab `#k` in a synced pane switches other synced panes to their own `#k`; missing `#k` triggers a non-invasive prompt to create it in that pane only.
- **No forced contiguous fill:** creating `#7` does not require `#5`/`#6`.
- **Blank tab chooser:** placeholder recent-app/app chooser assigns content kind to a blank slot.
- **Long-press/open menu:** assets can open in new split tab with focus or in background.
- **Drag/drop:** assets can be dragged across panes and dropped into target active slot.
- **Bounded windowing:** opened via `VWorkSurface` in centered work window with close control; wallpaper remains visible outside bounds.

### 2.3 Known gaps / next implementation pass
1. **Browser engine parity:** migrate browser implementation to `flutter_inappwebview` where platform-appropriate; keep web fallback explicit and capability-gated.
2. **Ad/popup blocking:** implement content blocker rules and `onCreateWindow` tab routing/interception.
3. **Live tab previews:** capture/maintain per-tab thumbnails (webview screenshot or lightweight preview) and render tab-as-thumbnail strip.
4. **Tab lifecycle:** keep webviews alive via `IndexedStack`/controller pool; preserve scroll/state per tab.
5. **Chooser integration:** replace placeholder chooser with real recent apps/windows/files/search sources.
6. **System-level item actions:** wire long-press/right-click “Open in New Split Tab / Background Tab” into browser links, files, history items, news/feed items, and document assets.
7. **Window controls:** add minimize/resize/expand/restore behavior per split pane and top-level work windows while preserving bounded visionOS layout.
8. **Tests/QA:** widget tests for sparse indexing, sync prompt behavior, no-contiguous-fill rule, drag/drop transfer, and bounded window constraints.
