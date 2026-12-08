# 乱莺剑 · 游戏内 Mod Menu 配置

进入游戏设置 → Mods Menu（模组菜单）→「乱莺剑 · 配置（重启生效）」。本页完整开放原有13项配置。

**全部设置保存后必须完全退出并重启游戏生效。** 返回标题、读档、换图或重新打开设置页不会更新正在运行的MOD。菜单标题、每项帮助及修改提示均提醒重启；连续调整时提示每3秒最多出现一次。

Mod Menu 1.3.0为独立前置，本组件不包含或替换其框架。游戏外UE MM负责安装/启用；旧EXE配置工具只编辑备用JSON，Mod Menu已保存的项目优先。

## 配置保存

菜单写入`ProjectPBZ/Content/Paks/~mods/PBZP2Routes.txt`。启动先读取本MOD的`config.json`，再对照同一Lua schema校验菜单文本并应用。原JSON保留，缺文件或缺字段时继续使用对应JSON值；非法字段保留该项JSON值，重复键、超大或损坏文本整体保留JSON配置并输出诊断。不使用热读取、运行时脚本替换或额外对象扫描。

菜单中的数值单位与JSON不一定相同，不要把文本数字直接复制进JSON。黑魔伤护体以减伤百分比、成功返还以实际扣费百分比显示，“复活后禁止切换武器”与旧allow字段反向对应；乱莺剑距离用米、杀气费用用原费用百分比。时长沿用秒，其余倍率沿用倍数。

迁移安装从玩家原有有效设置生成文本初值，保留旧配置；升级保留已有文本。恢复默认通过Mod Menu的恢复默认选项，保存并重启后应用。旧外部工具修改JSON时，已经存在的菜单字段仍优先。

## 安装菜单组件

新菜单整包沿用原MOD本体及前置，仅新增启动配置接线与独立菜单。已有Mod Menu时，将整包按路径合并到游戏根目录；保留自己的`config.json`和已有`PBZP2Routes.txt`。UE MM可导入整包，更新前备份管理器库及游戏副本，避免旧配置被新装默认值覆盖。

仓库中的旧`install.ps1`仍固定下载已发布的2.0.0原包；单独运行它不代表菜单组件已安装。手动从当前源码安装时，还需同步本仓库的`Scripts/config.lua`、`Scripts/mod_menu.lua`、`Scripts/configured_plan.lua`，并将`ModMenu/PBZP2Routes/main.js`放到`ProjectPBZ/Content/JavaScript/PBZModsMenu/Mods/PBZP2Routes/main.js`。首次迁移应保留玩家有效值生成文本；新装默认模板位于`ModMenu/PBZP2Routes.txt`，不要用模板覆盖已有设置。

## 开发验证

`tools/build_mod_menu.py`从Lua schema与菜单元数据生成JS和默认文本，默认值/范围只维护一份。`tests/test_mod_menu.py`需要Lua 5.4的lupa及Node，覆盖全部字段默认往返、范围/类型/枚举、百分比与距离换算、缺失/坏文本回退、原启动入口读取顺序、黑魔伤共享快照及派生伤害、注册/注销/失败和重启提醒。目录与mock检查不能代替游戏内页面和真实保存回读。
