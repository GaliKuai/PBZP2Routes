# 乱莺剑 Mod Menu 兼容分支的安装与诊断

此版本只发布在 `feat/modmenu-config` 分支，`main` 保持原版本。MOD 本体版本为 2.0.0，菜单组件 2.1.0，安装器修订 2.0.0-modmenu.1。全部配置在游戏启动时读取：**保存后完全退出并重启游戏生效，返回标题、读档和换图不会应用新值。**

## Agent 从 Git 地址安装

1. 克隆兼容分支到独立工作目录：`git clone --branch feat/modmenu-config https://github.com/GaliKuai/PBZP2Routes.git`。不要把仓库克隆进游戏或桌面。先读本文件和 `install.ps1`。
2. 运行 `powershell.exe -NoProfile -File .\install.ps1 -Mode Diagnose`。参考 Windows Steam 游戏 build 26936481，AppID 4115450；脚本校验真实 `platform/steam/PBZ.exe`。自动定位不唯一时用 `-GameRoot` 指定 Steam「浏览本地文件」打开的根目录。退出游戏、UE MM 和旧配置工具。
3. 检查前置 [官方 Mods Menu](https://www.nexusmods.com/phantombladezero/mods/149)。2026-12-08 核实最新版为 **1.5.0**，作者 SLEEP / Sleepy3812。依赖锁定信息和主包 SHA-256 位于 `dependencies/mod-menu.json`。没有发现可确认的作者 Git 仓库，不引用第三方收藏库。作者明确说“Please don't bundle or re-upload Mods Menu or hid.dll.”，所以仓库只记录官方链接，不转载框架或 DLL。
4. 已完整安装 1.3.0 或更新版本时，安装器保留现有框架、其他插件及全部已有设置。需要升级已有框架时按作者官方步骤或原管理器操作，不由本安装器覆盖。缺少前置时，由 agent 通过已登录浏览器打开依赖文件页，选 **Main / Mods Menu 1.5.0 / Manual download / Slow download**，取得官方 ZIP，然后运行下面的安装命令。若 Nexus 要求登录或验证码，交给玩家完成该步骤后继续，不能伪称自动下载完成。不要将带账号参数的临时链接写入 Git、日志或回复。
5. `powershell.exe -NoProfile -File .\install.ps1 -ModMenuArchivePath '<官方 Mods Menu ZIP>'`。缺前置时会自动校验并部署；也会读取仓库 `.cache/PBZModsMenu-1.5.0.zip`，缓存已被 Git 忽略。已有可用前置则可直接运行 `install.ps1`。安装器也支持程序从环境变量 `NEXUS_MODS_API_KEY` 请求官方 API 下载；是否允许下载取决于 Nexus 账号/API 权限，非会员不保证无人值守下载。密钥只从环境读取，不要求在命令行、聊天或仓库中填写。
6. 安装器固定下载兼容分支的[预发布包](https://github.com/GaliKuai/PBZP2Routes/releases/tag/v2.0.0-modmenu.1) `Luanying_2.0.0_ModMenu_Config_v2.zip`，校验 SHA-256，部署本体和独立菜单入口。离线可传 `-ArchivePath`、`-LoaderArchivePath`，前置用 `-ModMenuArchivePath`。首次没有 UE4SS 时从固定 PBZ 参考加载器安装必需文件和 UEHelpers，已有加载器及共享模块按原安全规则保留。未知加载器、未知 hid.dll 或残缺/过旧菜单停止安装；不能盲目覆盖来规避冲突。
7. `result=installed`、`filesVerified=24`、`menuRevision=2.1.0` 和 `restartRequired=true` 表示磁盘部署成功。`modMenuInstalled` 区分本次补装与保留已有前置。不表示已验证战斗或所有 MOD 组合。首次迁移从有效旧 `config.json` 生成菜单 TXT，按 Lua 的数值范围、单位、布尔和枚举转换；原 JSON 字节保留。已有 TXT 整文件保留，包括注释和未知键。无效或重复键 JSON 在新建 TXT 前拒绝迁移，原文件不改。字段无效则按 Lua 默认值回退并告警。
8. 启动后在游戏设置的 Mods Menu 中打开「乱莺剑 · 配置（重启生效）」，保存后完整重启。核对本次 UE4SS.log 的本体启动和 `MOD MENU loaded once`，再进适用角色场景实际验证功能。`Diagnose` 输出本地目录、菜单版本/存在状态和加载器状态，不扫描存档，不代表全部功能已验收。

## 文件所有权、失败与回滚

菜单框架在 `ProjectPBZ/Content/JavaScript/PBZModsMenu`，原生代理在 `platform/steam/hid.dll`；本 MOD 菜单入口在 `Mods/PBZP2Routes/main.js`。本组件按 TXT 读取，不需要额外 UE4SS Bridge。

菜单设置在 `ProjectPBZ/Content/Paks/~mods/PBZP2Routes.txt`，旧 `ue4ss/Mods/PBZP2Routes/config.json` 仅作备用，TXT 已有字段优先。不要用默认模板覆盖玩家 TXT；通用包不包含玩家 TXT，不将它作为管理器不可变文件登记。旧 EXE 配置工具只修改备用 JSON。

安装先暂存所有需要文件，验证完成才提交。失败回退本次菜单/依赖写入和本体；外部程序已改变的文件保留现场并告警，需核对备份。成功安装的备份位于 `platform/steam/.PBZP2Routes-backups`。需回滚时退出游戏和管理器，运行 `install.ps1 -Mode Rollback`（需要时附同一个 `-GameRoot`）：恢复本体和原菜单入口；首次安装则撤下本 MOD。共享 UE4SS、UEHelpers、Mods Menu 以及玩家 TXT 保留，以供其他 MOD 和再次安装使用。

## UE MM 管理的安装

已有 UE MM 条目或 `MANAGER_OWNED` 诊断时保留原管理器所有权，不用脚本绕过。先备份库、游戏中的 JSON/TXT 和条目清单，用兼容分支预发布 ZIP 更新原条目；菜单 JS 作为 InstallRoot 文件登记，确保只保留一个启用副本。Mods Menu 前置从官方 ZIP 单独导入/更新，不能把现有框架从游戏复制进本 MOD 包。

本安装器不改 UE MM 持久记录。若尚无 TXT，应按 `ModMenu/install-schema.json` 从有效旧 JSON 生成初值后再启动；不能直接套默认模板重置旧设置。分别核对库和游戏副本，保留原启用状态；TXT 不纳入库的受管覆盖清单。管理器回滚使用原管理方式及已备份的 ZIP/配置。

## 常见停止原因

| 诊断 | 处理 |
| --- | --- |
| `MODMENU_REQUIRED` / `MODMENU_DOWNLOAD` | 走官方登录下载流程，给 `-ModMenuArchivePath` 后重新运行；没有前置时不返回安装成功。 |
| `MODMENU_SHA256` / `MODMENU_ARCHIVE` / `MODMENU_VERSION` | 确认下载 1.5.0 Main 主包，不是 Bridge、指南、修复或其他版本；不要修改锁定哈希强行通过。 |
| `MODMENU_CONFLICT` | 识别 hid.dll 所有者，用原管理器/官方包修复残缺或过旧菜单；不覆盖未知工具。 |
| `MODMENU_CONFIG` | 备份并修复旧 JSON 语法/重复键；TXT 已存在则保留原文，不重新迁移。 |
| `MODMENU_CHANGED` / `MODMENU_ROLLBACK_CONFLICT` | 核对本次备份及文件归属，保留第三方改动后恢复；不要连续重放覆盖。 |
| `GAME_BUILD` | 未验证的游戏构建停止安装；先查适配、版本证据或恢复原版。 |
| `LOADER_PARTIAL` / `UEHELPERS_MISSING` / `LOADER_HELPERS` | 使用对应版本的完整 UE4SS 与共享模块，未知版本不能混装。 |
| `MANAGER_OWNED` / `CUSTOM_MOD_PATHS` / `DUPLICATE_MOD` | 查原管理器、实际加载目录和重复副本；通过原管理方式处理。 |
| `MOD_DISABLED` / `MOD_LIST_JSON_INVALID` / `RUNNING` | 修复启用列表或退出相关目标进程后再运行。 |

对外仅分享游戏 build、EXE SHA-256、版本、复现步骤及必要日志，去掉本机路径、账号、临时下载链接和密钥。没有真实干净游戏启动或战斗证据时应标记待测，不能把文件夹夹具当实机验收。
