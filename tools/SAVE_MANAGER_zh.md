# 完整存档备份与恢复

`save_manager.ps1` 是手动运行的 Windows 工具，独立于游戏 Mod。不启动游戏、不建立后台任务，也不自动清理历史备份。仅修改用户指定的备份目录；恢复必须明确加入 `-Apply` 才会修改目标存档。

备份单位始终是完整 `save00`，包括 `mod_settings.bin`、`persistent`、世界、角色和其余文件。不要将旧的 `mod_settings.bin` 或藏身处库存单独放回新世界，否则可能使物品归属、钱包对账和领取记录不一致。

## 使用前

- **手动备份**只读取当前 `save00`，将副本写入备份目录。请正常保存退出 Noita，关闭正在使用的 EW 联机代理。Steam 可以保持运行，无需额外参数。启用了 Noita 云同步时，建议等同步完成后再备份。若校验发现复制期间源文件有变化，本次备份会停止，待文件稳定后可重试。
- **查看、校验和预览**允许 Noita、EW 代理和 Steam 保持运行，包括 `List`、`Verify`、`Backup -CheckOnly` 和未加 `-Apply` 的 `Restore`。
- **实际恢复**（`Restore -Apply`）会替换本地 `save00`。请正常退出 Noita 和 EW 代理。如果目标电脑启用了 Noita 云同步，等同步完成后退出 Steam。如果已确认目标电脑关闭了 Noita 云同步，Steam 可以保持运行，执行恢复时加上 `-SteamCloudDisabled` 即可。这个参数只向工具声明当前设置。

自定义代理程序名可通过 `-AdditionalWriterProcessName '你的程序名'` 补充，名称不含 `.exe`。

使用 Windows PowerShell 5.1 或 PowerShell 7。下面示例在项目根目录 `G:\NoitaMods` 执行。`RemoteSigned` 只作用于本次 PowerShell 进程，不修改系统策略。

```powershell
$savePath = Join-Path $env:USERPROFILE 'AppData\LocalLow\Nolla_Games_Noita\save00'
$backupPath = 'G:\NoitaMods\backups'
$installedMod = 'D:\SteamLibrary\steamapps\common\Noita\mods\noita_hideout'
```

`-SaveDirectory` 可指向其他位置，但必须是完整 `save00` 目录。`-BackupDirectory` 默认是本工具所在项目的 `backups`，可以改用其他本地磁盘；不能与存档目录重叠，也不能放在 Mod 或工坊目录内。第一版不支持 UNC 网络路径、符号链接或目录联接。`-ModDirectory` 应指向实际游玩的已安装 Mod，而非可能更新的项目源码；安装目录不同请修改 `$installedMod`。未指定此参数或找不到版本时记录为 `unknown`。清单保留版本的参考目录；工具无法从存档推断最后游玩时实际加载的版本。

## 备份、列出和校验

先预览，不创建目录、不复制文件：

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action Backup -SaveDirectory $savePath -BackupDirectory $backupPath -CheckOnly
```

实际备份：

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action Backup -SaveDirectory $savePath -BackupDirectory $backupPath -ModDirectory $installedMod -Note '升级前'
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action List -BackupDirectory $backupPath
```

每次备份都会生成独立的 `SnapshotId`，例如 `20261126T120000Z-0123456789abcdef0123456789abcdef`。将实际输出的 ID 填入变量：

```powershell
$snapshot = '这里替换成实际 SnapshotId'
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action Verify -BackupDirectory $backupPath -SnapshotId $snapshot
```

备份包含 `manifest.json` 和完整的 `save00` 子目录。清单记录格式版本、UTC 时间、Mod 版本、备注、文件目录清单、大小和 SHA-256。复制前后的源文件集和哈希必须一致，副本也必须通过完整校验；随后才把 `.partial` 目录更名为正式快照。失败的 `.partial` 不列为可恢复快照，保留供检查，不自动删除。

`List` 只读取并检查清单格式，不逐个重算所有文件；需要确认内容时使用 `Verify`。它会拒绝缺失、多余或被篡改的文件，以及危险路径、重复路径和链接。历史快照默认全部保留，旧快照不会被新备份覆盖。空间不足会报错，工具不以删除旧备份腾空间。

## 恢复

先预览指定的完整快照。预览会校验快照，但不会备份、创建恢复目录或写目标存档：

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action Restore -SaveDirectory $savePath -BackupDirectory $backupPath -SnapshotId $snapshot
```

确认日期、Mod 版本、目标存档位置，以及这次操作会回滚整份存档后，显式执行：

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\save_manager.ps1 -Action Restore -SaveDirectory $savePath -BackupDirectory $backupPath -SnapshotId $snapshot -ModDirectory $installedMod -Apply
```

如果目标电脑已关闭 Noita 云同步，并希望保持 Steam 运行，在上面这条实际恢复命令末尾加上 `-SteamCloudDisabled`，即以 `-Apply -SteamCloudDisabled` 结尾。

工具依次执行：

1. 校验目标备份并检查游戏和联机代理进程。默认同时检查 Steam 进程。
2. 当前 `save00` 存在时，先建立并验证一份 `pre-restore` 完整备份；失败则不动当前存档。
3. 在目标存档的同一父目录建立临时恢复目录，恢复完整快照并验证。再次确认当前存档自备份后没有变化。
4. 把当前目录更名为 `save00.before-restore-时间-ID`，再把临时目录更名为 `save00`。整目录替换，旧存档的多余文件不会混入。
5. 校验最终目录。切换失败时尝试回退原目录；若出现新写入进程或目标被占用，会停止并给出保存各份数据的位置，不强行覆盖。

旧目录和恢复前备份都保留。目标 `save00` 原本不存在时跳过“备份现状”，但要求其父目录已经存在。失败后不要只凭目录名字删除数据；先按输出检查和校验。即使失败，工具也不会清理保留的旧目录或临时副本。

恢复的两次目录更名不是一个原子操作。如果期间突然掉电，`save00` 可能暂时不存在，但原目录和已验证的恢复前备份仍保留；重新运行前先检查这些目录，避免启动游戏后创建新档覆盖判断依据。

如果启用了 Noita 云同步，恢复后启动 Steam 遇到云冲突时，请核对本地与云端副本，保留想继续使用的那份。关闭了云同步的玩家可直接启动游戏核对进度。

## 保证范围和跨机、联机使用

前后哈希能发现观察到的源文件变化，但多文件复制不是原子快照；没有变化不等于证明整个存档内部在同一时刻提交。正式目录更名只表示文件校验已完成，不是断电下的物理落盘保证。工具不解析二进制库存、不修复存档逻辑，也不保证游戏可以加载一份原本就损坏的存档。

同一玩家跨电脑迁移时，复制整个快照目录并先 `Verify`，配套安装同一版 Mod；不要在两台电脑同时推进同一份存档后尝试合并。完整备份会保留藏身处与 EW 所有者身份，不要把自己的存档作为另一位玩家的新档使用。

EW 房主世界和其他玩家的结算记录不一定保存在这台电脑的 `save00`。只回滚一个人的旧库存，不能保证与当前房间一致。联机恢复需与房主、相关玩家采用配套的恢复点，并同时保留各自所需的联机代理数据；本工具不自动查找、备份或恢复代理数据，不自动协调其他电脑。恢复前应先完成这项核对。

## 开发验证

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\save_manager_spec.ps1
```

测试只在项目 `work` 下建立隔离目录，使用模拟文件和进程查询，不读取真实个人存档，也不启动游戏。覆盖预览零写入、完整备份、篡改与路径注入拦截、写入进程拦截、恢复前备份失败、整目录恢复、切换失败和安装后校验失败的回滚，以及复制期间源内容变化。联接点集成测试在系统禁止创建测试联接时会明确标为跳过。
