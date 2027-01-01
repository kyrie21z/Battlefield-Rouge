> [!NOTE]
> **历史原型归档**：本文记录早期 *Battlefield Rouge* 垂直切片（锤砸占点原型）的手感待办，仅保留作开发溯源。现行 **Mind Freak** 项目总览、核心玩法闭环与完整系统设计请参见 [README.md](README.md)、[docs/Core_Loop.md](docs/Core_Loop.md) 与 [docs/SYSTEM_OVERVIEW.md](docs/SYSTEM_OVERVIEW.md)。

# TODO

后续要优化、但当前不急着做的事项。正在做的工作不放这里；做完一项就删掉，需要留档的写进提交说明或 `docs/adr/`。

设计排期以 `docs/MVP_Scope.md` 和 `docs/Cut-001b.md` 为准。下面是当前可玩版本（锤砸占点）的手感债，不是新 MVP 的任务列表。

## 场景

- [ ] 三个战区还是灰盒（纯色方块）。下一步可以用 Toon Shooter Game Kit 自带的环境模型（集装箱、木箱、沙袋、围栏等）替换掩体方块，地面和墙换成 Kenney Factory Kit / City Kit (Industrial)。替换时保留每个掩体的碰撞体和 `navigation_geometry` 分组。
- [ ] 据点建筑还是灰盒方块，锤是方块加棍子的占位模型，旗是一根灰杆加一块绿布。换成许可清楚的现成模型（见 `docs/ASSETS.md`）。
- [ ] 旗杆升起本身没有单独音效。冲击波已经有音效和扩散环（ADR 0007），逃走的小怪不算击杀。

## 敌人

- [ ] **Boss 关强度待试玩确认**（ADR 0004）。玩家站着不动、不还手，Boss 加 6 个小敌人 1.7–2.6 秒（多次实测）就能打死。Boss 的数在 `actors/enemy/boss.tscn`，站位在 `tools/gen_zones.py` 的 `BOSS_AT` 和 `enemies`。
- [ ] **敌人强度待试玩确认**。敌人子弹现在是 30 m/s（原 18 m/s），不做提前量预判；下面「20 米外单个敌人 8 秒内，玩家站着不动掉约 100 血，左右横移几乎不掉血」是旧速度下的观测，提速后要重新试玩。4 个敌人同时站桩对射仍然很快阵亡。可调参数在 `actors/enemy/enemy.gd`：`projectile_speed`、`accuracy_deg`、`burst_pause`、`damage_min`/`damage_max`、`reaction_time`。
- [ ] 子弹迎面飞来时，开头几米会和敌人模型重叠，不太容易看清。可以考虑加枪口火光（见下一条）或子弹拖尾。
- [ ] 敌人开枪时没有枪口火光，玩家只能靠声音和弹着点判断谁在开枪。
- [ ] 被击中时没有受击动画（模型自带 `HitReact`，需要用 AnimationTree 叠加播放）。
- [ ] 玩家受伤时只有红色闪屏，没有伤害方向提示。
- [ ] 交火时只会原地左右横移，不会主动绕侧或换掩体。
- [ ] 只有一种敌人。模型里还有霰弹枪、狙击枪等武器，可以做出不同类型的敌人。

## 工程

- [ ] 把 `/tmp` 里的无界面验证脚本（射击击杀、增益数值、增益在载入场景时生效、死亡清零、完整流程：清敌 → 占点 → 选增益 → 第 2 战区 → 胜利 → 重开 → 阵亡）整理进仓库，放在 `tests/`，方便组员重复运行。占点流程已经有 `tests/capture_hammer_test.tscn`，其余的还在 `/tmp`。
- [ ] **复现（AC-07）只在本机验证过**（ADR 0005）。换一台机器或在 CI 上跑 `tests/fixture_test.tscn`，如果哈希和本机不同，要查是浮点还是物理的差异。真人录屏也没有，机器人是简单玩家，`FX-001` 能赢不代表难度合适。
