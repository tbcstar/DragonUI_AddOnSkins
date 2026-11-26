

<div align="center">

![Interface Version](https://img.shields.io/badge/Interface-30300-blue)
![WoW Version](https://img.shields.io/badge/WoW-3.3.5a-orange)
[![Version](https://img.shields.io/badge/Version-v1.+-green)](https://github.com/PentSec/DragonUI_AddOnSkins/releases/tag/v3.0.1)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Support-Ko--fi-ff5e5b?logo=ko-fi)](https://ko-fi.com/pentsec)
![Downloads](https://img.shields.io/github/downloads/PentSec/DragonUI_AddOnSkins/total?label=Downloads&color=%23a400ff)


Found a bug? [Open an issue](https://github.com/PentSec/DragonUI_AddOnSkins/issues).
### Join Discord: ⬎

[![](https://dcbadge.limes.pink/api/server/https://discord.gg/uVsEaAUGcx)](https://discord.gg/uVsEaAUGcx)
</div>

<div align="center">
 <h1>DragonUI AddOnSkins</h1>
</div>

A companion addon for **[DragonUI](https://github.com/NeticSoul/DragonUI)** (World of Warcraft 3.3.5a) that reskins
third-party addons so they match DragonUI's visual theme.

It is a standalone project: it depends on DragonUI at runtime, but it does not
modify DragonUI or DragonUI_Options, and it never reads or writes their
SavedVariables.

---
## Downlaods & Requirements

- **[DragonUI_AddonSkins Stable](https://github.com/PentSec/DragonUI_AddonSkins/releases/latest/download/DragonUI_AddOnSkins.zip)**, this a Stable version. if you wanna test a beta [Download  this](https://github.com/PentSec/DragonUI_AddOnSkins/archive/refs/heads/main.zip) one, _It might contain a ton of bugs or be broken._
- **[DragonUI](https://github.com/NeticSoul/DragonUI)**, installed and enabled.

## Addons Skinned

- **[Details! Damage Meter skin](https://warperia.com/addon-wotlk/details-damagemeter/)**
- **[Skada](https://warperia.com/addon-wotlk/skada/)**
- **[CompactRaidFrame](https://gitlab.com/tsoukie-3.3.5/compactraidframe)**
- **[WIM](https://warperia.com/addon-wotlk/wowinstantmessenger/)**
- **[DBM](https://warperia.com/addon-wotlk/dbm-warmane/)**
- **[BigWigs](https://warperia.com/addon-wotlk/bigwigs)**
- **AzerothAdmin** (the GM tool; not on a download site, install it from this fork)


## Installation

1. Copy the `DragonUI_AddOnSkins` folder into
   `World of Warcraft/Interface/AddOns/`.
2. Ensure `DragonUI` is installed and enabled.
3. Enable `DragonUI_AddOnSkins` in the addon list and log in.


Applying or removing a skin takes effect immediately;

### Support me ❤️ ⬎

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/D5R327PO99)

## 简体中文版说明（CoA 客户端）

本分支只发行简体中文一种语言：

- `Locales/` 只保留 `zhCN.lua`，并把它注册为默认语言表；`Core.lua` 的 `addon.L` 固定取 zhCN。
  之所以要固定，是因为升天（Ascension / CoA）客户端 `GetLocale()` 回的是 `enUS`（界面本身是中文），
  照原逻辑会一直落到英文表；DragonUI 自己的语言选择也不会再把本插件拉回英文。
- 用到但原本不在任何语言表里的四句 WIM 提示已补齐中文；皮肤设置页的所有文本都走 `L[...]`。

要恢复上游的多语言行为：从上游取回 `Locales/` 九种语言文件与 `Load_Locales.xml`，
并把 `Core.lua` 里的 zhCN 换回 `DUI.GetActiveLocale()`。

### AzerothAdmin 皮肤

`Skins/AzerothAdmin/` 把 AzerothAdmin（GM 工具）的浅灰窗口换成 DragonUI 的深色面板：
主窗口、两个弹窗与小菜单加 1px 描边，页签栏加深色底与金色下划线，标签页文字走强调色，
按钮用 DragonUI 的深色按钮，标题与版本行改成金色与灰白。

做法是**只改颜色**：AzerothAdmin 用 FrameLib 建帧时每个窗口、按钮恰好有一块纯色 BACKGROUND 纹理，
皮肤直接给这些纹理 `SetVertexColor`，不动锚点、尺寸、脚本和存档；关掉开关时逐块还原原色
（客户端答不上 `GetVertexColor` 时按 AzerothAdmin 自己的 style 复算）。
所以插件自带的配色预设与这套皮肤可以共存；点「更新更改」或 `/reload` 之后皮肤会重新盖上。

- 开关：DragonUI 设置 → 插件皮肤 → 「AzerothAdmin 皮肤」；首次登录且从未选过时自动打开。
- 「背景不透明度」滑条调窗口底色，与 Details! 的同类滑条共用一套设置。
- 在 `Skins/Load_Skins.xml` 里本皮肤排在其他皮肤之后。

## License

MIT for project-authored code. Bundled third-party libraries keep their own
licenses;
