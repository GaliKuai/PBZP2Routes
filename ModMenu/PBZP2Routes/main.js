"use strict";
// Generated from Scripts/config.lua and Scripts/mod_menu.lua.
const descriptor = {
  "id": "PBZP2Routes",
  "file": "PBZP2Routes.txt",
  "store": "mods",
  "version": "2.1.0",
  "title": "乱莺剑 · 配置（重启生效）",
  "description": "全部选项均在游戏启动时读取。保存后完全退出并重启游戏生效；返回标题、读档或换图不会应用新值。",
  "settings": [
    {
      "type": "heading",
      "label": "杀气费用"
    },
    {
      "key": "costFactor",
      "label": "杀气消耗（原费用%）",
      "help": "填写80表示原生费用的80%；0免费，100原生。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 80.0,
      "min": 0,
      "max": 300,
      "step": 5,
      "slider": false
    },
    {
      "type": "heading",
      "label": "鸣剑后撤"
    },
    {
      "key": "retreatRootScale",
      "label": "鸣剑动画位移倍率",
      "help": "只调整鸣剑原动画根运动位移。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 1.2,
      "min": 0,
      "max": 3,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "retreatDistance",
      "label": "额外后撤补偿（米）",
      "help": "以米设置；碰撞、原生目标资格及动作规则仍保留。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 1.8,
      "min": 0.0,
      "max": 30.0,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "retreatStart",
      "label": "后撤补偿开始",
      "help": "秒；相对鸣剑动作开始。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.32,
      "min": 0,
      "max": 1,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "retreatDuration",
      "label": "后撤补偿时长",
      "help": "秒；不改变鸣剑动画总长度。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.58,
      "min": 0.01,
      "max": 1.5,
      "step": 0.05,
      "slider": false
    },
    {
      "type": "heading",
      "label": "追击范围"
    },
    {
      "key": "bbFocusRadius",
      "label": "技能索敌范围（米）",
      "help": "以米设置；碰撞、原生目标资格及动作规则仍保留。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 15.0,
      "min": 0.0,
      "max": 100.0,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "bbMaxSnapDistance",
      "label": "最大追击距离（米）",
      "help": "以米设置；碰撞、原生目标资格及动作规则仍保留。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 8.0,
      "min": 0.0,
      "max": 100.0,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "bbSnapFocusRadius",
      "label": "追击节点索敌范围（米）",
      "help": "以米设置；碰撞、原生目标资格及动作规则仍保留。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 15.0,
      "min": 0.0,
      "max": 100.0,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "bbSnapMaxRadius",
      "label": "追击节点最大范围（米）",
      "help": "以米设置；碰撞、原生目标资格及动作规则仍保留。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 15.0,
      "min": 0.0,
      "max": 100.0,
      "step": 0.1,
      "slider": false
    },
    {
      "type": "heading",
      "label": "追击时序"
    },
    {
      "key": "bbSnapStart",
      "label": "追击节点开始",
      "help": "秒；相对 P2_BB 动作开始。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.18,
      "min": 0,
      "max": 1,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "bbSnapDuration",
      "label": "追击节点时长",
      "help": "秒。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.42,
      "min": 0.01,
      "max": 1.5,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "bbWarpStart",
      "label": "追击位移开始",
      "help": "秒；两处原生位移修正节点同步。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.182,
      "min": 0,
      "max": 1,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "bbWarpDuration",
      "label": "追击位移时长",
      "help": "秒；两处位移修正节点同步，不改变动画速度。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.418,
      "min": 0.01,
      "max": 1.5,
      "step": 0.05,
      "slider": false
    }
  ]
};
let lastReminder = -Infinity;
descriptor.onChange = function () {
    const active = globalThis.PBZModsMenu, now = Date.now();
    if (active && typeof active.toast === "function" && now-lastReminder >= 3000) {
        lastReminder=now;active.toast("乱莺剑：配置需要保存并重启游戏后生效。");
    }
};
const menu=globalThis.PBZModsMenu || (globalThis.PBZModsMenu=[]);
if (typeof menu.register === "function") {
    const result=menu.register(descriptor);
    if (!result || !result.ok) throw new Error("PBZP2Routes menu registration failed");
} else menu.push(descriptor);
exports.stop=function(){const active=globalThis.PBZModsMenu;if(active&&typeof active.unregister==='function')active.unregister(descriptor.id);};
