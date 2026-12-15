# AGENTS.md

本文件是 **GunsmithLib Standard Ammo Library** 的通用开发约定，供 AI 编程代理和维护者使用。**本模组的所有 Minecraft 版本分支共用这一份内容，因此这里不记录任何具体的 Minecraft、加载器、前置或工具链版本号；许可证自身的版本标识除外。**

## 1. 最高优先级：版本中立

- 本文件只描述定位、架构、目录、流程和长期约束；不写 Minecraft、加载器、映射、Java、Gradle、TaCZ、GunsmithLib 或本模组的具体版本号。
- 执行任务前，先读取**当前分支**的 `gradle.properties`、`build.gradle`、`settings.gradle` 和 `src/main/resources/META-INF/mods.toml`，确认实际的工具链、依赖版本与版本范围。不要用记忆或其他分支的版本代替。
- 版本号、依赖坐标、版本范围和映射配置集中在构建配置及模板中。业务代码、枪包 JSON 和本文件都不要复制一份版本常量。
- 具体类名、方法签名、资源 JSON 结构和加载器 API 可能随分支变化。动手前对照当前分支的依赖和周围实现；本文件中的架构名词不代表跨版本稳定的 API 签名。
- 只有当某条规则对所有受支持版本都成立时，才写入本文件。只对某个版本成立的说明留在该分支的代码、注释或更新日志中。
- 更新本文件时，所有 Minecraft 版本分支应保持内容一致；跨分支移植代码时，只共享约定，不假设代码可以直接原样编译。

## 2. 项目定位

这是一个围绕 **TaCZ（Timeless and Classics Zero）** 和 **GunsmithLib** 的枪包/弹药扩展模组，使用 TaCZ 枪包数据格式提供：

- 标准弹药变体，以及它们使用的枪械/配件索引、数值和使用逻辑；
- 通过枪包 JSON 声明的扩展能力，例如弹药价格、切割弹头、红石命中效果等；
- 支撑这些内容的自定义物品、方块、实体、状态效果、粒子、声音、交易、世界生成和 Java/Lua 逻辑；
- 配套的数据生成、客户端渲染和本地化资源。

项目的稳定标识是：

- mod id：`gunsmithlib_std_ammo`
- Java 根包：`cn.chloeprime.gunsmithlib_std_ammo`
- 主类：`GunsmithLibStdAmmoMod`
- 资源命名空间：`gunsmithlib_std_ammo`

除非任务明确要求做破坏性改名，否则不要修改这些标识、既有注册名和数据 ID。

## 3. 代码与资源地图

```text
src/main/java/cn/chloeprime/gunsmithlib_std_ammo/
├─ GunsmithLibStdAmmoMod.java   主类：注册配置和各类 DeferredRegister
├─ api/                         对外公开的事件/API，改动需谨慎
├─ common/                      双端通用逻辑：内容注册、事件系统、枪包扩展、工具类
│  ├─ gunpack/                  枪包扩展数据与相关系统
│  ├─ item/ block/ entity/      原版风格内容注册及行为
│  ├─ effect/ particle/ level/ 状态效果、粒子、群系标签等
│  └─ rpg/ util/                伤害类型、基础工具
├─ client/                      仅客户端：渲染器、粒子、提示文本、客户端初始化
├─ data/                        服务端与客户端的 DataProvider
└─ mixin/                       对原版、TaCZ、GunsmithLib 的混入

src/main/resources/
├─ assets/gunsmithlib_std_ammo/ 模型、贴图、语言、声音、显示配置、枪包脚本等
├─ data/gunsmithlib_std_ammo/   枪包索引/数据、配方、标签、脚本、世界生成等
├─ data/tacz/                   对 TaCZ 数据的标签补充
├─ docs/changelogs/             按发布版本记录的更新日志
├─ gunpack.meta.json            TaCZ 枪包命名空间声明
└─ META-INF/mods.toml           模组元数据模板

src/generated/resources/        DataGenerator 产物，也是主资源集的一部分
```

- `build/`、`.gradle/`、`.idea/`、`run*/` 是本地开发产物，不是源码。`run/` 下可能出现用于测试的第三方模组和枪包，不要把它们当成项目内容或提交回仓库。
- 命名空间资源统一通过 `GunsmithLibStdAmmoMod.loc(...)` 生成，不要散落字符串拼接或直接构造带命名空间的 `ResourceLocation`。
- 客户端专用类只放在 `client/` 或只在客户端 Mixin 配置中引用；双端事件先判断逻辑端，避免专用服务端崩溃。

## 4. 架构与核心机制

### 4.1 注册与入口

- 主类负责注册配置，并调用 `GSABlocks`、`GSAItems`、`GSAEntities`、`GSAMobEffects`、`GSAPotions`、`GSAParticleTypes`、`GSASoundEvents` 等类的 `init(bus)`。
- 内容使用 `DeferredRegister` 和 `Supplier` 注册。新增注册项时沿用对应注册类，不要绕过它直接写注册表。
- 事件处理通常通过 `@Mod.EventBusSubscriber` 的静态方法订阅；配置集中在 `GSACommonConfig`。新增配置键不要重命名已有键，并为新键提供合理默认值。
- 世界状态修改、实体生成、交易和数据库刷新等服务端逻辑，必须在服务端执行；共享事件不要依赖客户端类。

### 4.2 枪包扩展数据

- Mixin 把 `gunsmithlib_std_ammo_extension` 字段挂到 TaCZ 的枪械数据和弹药索引对象上，由 Gson 反序列化为 `GSAGunpackExtension`。
- `EnhancedGunData` 与 `EnhancedAmmoData` 暴露该扩展。`GSAGunpackExtension.forGunOrAmmo(...)` 的查找顺序是**枪械配置优先，其次弹药配置**；使用方不要绕过它另写一套读取顺序。
- 当前扩展字段包括 `slicing_shot`、`slicing_shot_model_override`、`price`、`redstone`。它们分别服务于切割弹头、切割弹头模型覆盖、交易价格和命中方块时的红石行为。
- 新增扩展属性时：在 `GSAGunpackExtension` 增加字段/读取方法，沿用 `@GunpackProperty`；新增相应数据检查与使用方；在枪包 JSON 中保持扩展块可选，旧枪包缺少该字段时应安全回退。只在需要挂载新数据对象或新增反序列化入口时才改 Mixin。
- `SlicingWarhead.Properties` 等嵌套数据有自己的 Codec/反序列化规则。改字段名或必填性前，先检查现有枪包 JSON 与网络/NBT 序列化路径。
- 变体枪械数据应以当前分支的默认/基础枪械数据为底稿，只保留与弹种直接相关的差异（`ammo`、`bullet` 弹道/伤害/精度参数（含 `inaccuracy`）、`rpm` / `burst_data` 射速与连发参数、`recoil` 后坐力曲线、`gunsmithlib_extension` 中的弹药效果等）。部分旧变体可能沿用过旧版 TaCZ 的枪械数据；它们与当前默认枪械在切枪/装填时间、重量、脚本参数、配件白名单、`fire_mode_adjust` 等方面的差异不属于弹种特性。新增变体或适配新武器时不要整份照抄旧变体，也不要把这些遗留字段当成弹种规则；精度、RPM/连发和后坐力属于弹种特性，不应归入旧枪械数据。

### 4.3 数据驱动系统

- `GSABulletPriceDatabase` 从所有已加载弹药索引的扩展价格构建商人交易表，并在 `OnDatapackSyncEvent` / `LevelEvent.Load` 时重建；`BulletPriceDatabaseUpdateEvent` 是对外通知入口。
- `RedstoneAmmoSystem` 在弹药命中方块后根据扩展数据临时覆盖红石输出；`SlicingShotSystem` 在枪械命中后生成 `SlicingWarhead`。
- 任何依赖枪包、数据包或标签的静态缓存，都必须在相关加载/重载事件后失效并重建，**不要在类初始化时永久缓存**。既有的数据重载监听器是参考实现。
- 市场交易、配方和其他数据驱动内容应尽量从枪包/配置推导；不要为单个弹种在主流程里堆叠特判。

### 4.4 Mixin

- Mixin 只在 TaCZ、GunsmithLib 或原版公开 API 不足以完成目标时使用；优先缩小注入面，避免不必要地改写外部模组逻辑。
- 新增 Mixin 后必须同步更新 `src/main/resources/gunsmithlib_std_ammo.mixins.json`；客户端 Mixin 放在 `client` 列表。`required: true` 和默认注入要求意味着目标不匹配会在运行时暴露。
- Mixin 添加的成员使用 `gunsmithlib_std_ammo$` 风格前缀和 `@Unique`，避免与其它模组冲突。跨版本移植时重新核对目标类、方法名和描述符。

## 5. 枪包数据与资源约定

- `src/main/resources/data/gunsmithlib_std_ammo/index/` 存放 TaCZ 的索引数据（如弹药、枪械、配件的展示元数据）；`data/guns/` 等目录存放具体行为数据。`assets/` 下的 `display/`、`geo_models/`、`textures/`、`lang/`、`sounds/`、`scripts/` 与索引引用配套维护。
- 新增弹药变体时，参考同类的现有弹药：添加 `index/ammo/<id>.json`，以及必要的枪械索引、枪械数据、显示配置、模型/贴图、语言条目和配方。价格等自定义能力放在 `gunsmithlib_std_ammo_extension` 中。
- 弹药 ID 使用小写 snake_case。`index/ammo/sorting.md` 记录当前分支的 `sort` 命名与分类规则；新增或调整弹药排序前先读它，不要凭猜测编造排序值。
- 语言至少同步维护 `en_us.json` 与 `zh_cn.json`。新增可翻译文本时两边一起补，避免只改一侧。
- 配方、标签、战利品表、模型、方块状态等优先经过 `data/`、`data/client/` 中的 DataProvider 生成；修改生成结果时，改 Provider 后运行 `runData`，不要只手改 `src/generated/resources/`。生成后检查 diff，避免把无关产物一起提交。
- 手工维护的 TaCZ 枪包数据属于 `src/main/resources`，不要和 DataGenerator 产物混在一起改。若同一路径有两处来源，先确认构建时的实际覆盖关系。
- Lua 脚本按 TaCZ 约定放在 `assets/.../scripts/`（客户端状态机/表现）与 `data/.../scripts/`（数据侧逻辑）。改脚本时同时核对 `index`/`data` 中的脚本引用和参数名。
- 新增贴图、模型、声音或衍生美术前确认来源与许可证。不要从 `run/` 里的第三方枪包复制素材进项目。

## 6. 常见改动流程

1. **先读版本与现状**：查看当前分支构建配置、相关源码/资源示例、`git status`，以及被改文件的现有实现。
2. **确定最小改动面**：数据能表达的能力优先用枪包 JSON/DataProvider；共享行为放进 `common` 的既有系统；只有 API 确实缺失时才加 Mixin。
3. **保持兼容**：不要改名已有注册 ID、配置键、数据路径或公开 API；需要改变数据结构时保留旧字段读取或提供迁移。涉及存档、网络同步或自定义实体时，检查双端一致性和持久化兼容性。
4. **补齐双端表现**：新的物品/方块/实体的模型、贴图、语言、掉落、标签、配方、声音和粒子等，使用现有注册和生成体系补全。
5. **本地验证**：至少编译构建；涉及玩法时按需要启动客户端/服务端实际验证；涉及数据重载时验证重载后行为；涉及渲染/脚本时验证客户端。不要只凭静态阅读判断运行正常。
6. **检查产物**：确认没有无关的生成文件、日志、运行目录内容或第三方资源进入改动；不要把临时文件留在仓库。
7. **记录用户可见变化**：有需要时按现有格式更新 `src/main/resources/docs/changelogs/` 中对应发布版本的日志；版本文件由当前发布版本决定，不写进本通用文档。

## 7. 构建与验证命令

在仓库根目录使用已提交的 Gradle Wrapper，遵守当前分支的构建配置：

```bash
./gradlew build
./gradlew runClient
./gradlew runServer
./gradlew runData
```

Windows 使用 `gradlew.bat`。确有需要时再运行 `runData`，因为它会批量改写 `src/generated/resources/`。

- 构建/运行版本、Java 工具链和内存参数由当前分支构建脚本决定；不要为了让本地环境通过而擅自升级或降级游戏、加载器、映射和依赖。
- 当前工程以编译与实机运行为主要验证手段；如果当前分支提供了测试任务或 GameTest，也一并执行。在结论中只报告实际运行过的检查及结果。
- 不要运行发布/上传任务，除非任务明确要求；凭据不写入仓库。未经明确要求不要创建提交或推送。

## 8. 许可证与归属

- 代码和原创资源按 `LICENSE-ORIGINAL-PART` 的适用范围分发（GPL-3.0-or-later），但其中明确排除的文件（例如指定的商人皮肤）不在此列。
- 从 TaCZ Default Gunpack 修改而来的美术资源按 `LICENSE-TACZ-MODIFICATIONS`（CC-BY-NC-ND-4.0）处理。不要把这类资源当成 GPL 素材，也不要移除或改写许可声明、作者署名和来源说明。
- 新增第三方代码或素材必须有可追溯来源和兼容的许可证；不确定来源时先查清再引入，不要自行补一个许可头。

## 9. 修改本文件时的检查清单

- 内容是否仍然不包含任何具体游戏/加载器/前置/工具链/模组版本号？
- 是否只写跨版本都成立的定位、架构、目录和流程，而没有把某个分支的临时实现写死？
- 是否准确引用了当前存在的目录、文件和机制？若分支结构不同，应把通用描述调整为各分支共有的事实，或把细节留在对应分支代码中。
- 修改后内容是否应原样同步到所有 Minecraft 版本分支？
