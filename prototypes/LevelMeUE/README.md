# LEVEL ME | UE5 開発環境の準備

UE 5.5 を対象にした独立の演出試作。Flutterから主戦番号だけを渡し、別アプリで4秒間の攻防を繰り返す。通常版のGodot本戦とセーブは維持する。UE上での操作・勝敗の確定・報酬付与は未実装。

[主人公の試作](../../docs/images/ue-study-1.png) · [地下闘技場](../../docs/images/ue-study-2.png) · [夜の屋上](../../docs/images/ue-study-3.png)

画像はBlenderでの再読込結果。LinuxでGodot 4.5.1による戦場変換、Blender 4.3.2による生成と描画を確認済み。Windows、UE5、Niagara、Androidの手順は実行前。

## 1. Windows PCを準備する

- 開発機の目安はWindows 11 x64、メモリ32 GB以上、専用GPUメモリ8 GB以上、SSD空き200 GB以上。購入前に[公式の推奨環境](https://dev.epicgames.com/documentation/en-us/unreal-engine/hardware-and-software-specifications-for-unreal-engine?application_version=5.5)と利用する端末の要件を確認する。
- [Epic Games Launcher](https://www.unrealengine.com/download)のライブラリからUE 5.5系をインストール。オプションでAndroidを含める。Epicアカウントとライセンスの確認は所有者が行う。
- Visual Studio 2022に「C++によるゲーム開発」、MSVC v143、Windows SDKを追加。[UE向けVisual Studio設定](https://dev.epicgames.com/documentation/en-us/unreal-engine/setting-up-visual-studio-development-environment-for-cplusplus-projects-in-unreal-engine?application_version=5.5)を参照。
- Git for Windows、Python 3.11以上とpyランチャー、[Blender 4.3.2](https://download.blender.org/release/Blender4.3/)、[Godot 4.5.1 Standard](https://godotengine.org/download/archive/4.5.1-stable/)を導入。Godotは戦場の素材変換に使う。展開したフォルダー内のconsole版を指定する。
- リポジトリを短いパスに取得し、PowerShellで以下を実行する。既存の作業コピーを使う場合はcloneを省く。PR中は対象ブランチをチェックアウトする。

```powershell
git clone https://github.com/mackywild/Level-Me.git C:\dev\Level-Me
Set-Location C:\dev\Level-Me\prototypes\LevelMeUE
$godot = 'C:\Tools\Godot\Godot_v4.5.1-stable_win64_console.exe'
py -3 --version
& $godot --version
.\Tools\windows.ps1 -Godot $godot -PreviewOnly
```

BlenderやUEの場所が標準と違う場合は `-Blender 'D:\Blender\blender.exe' -Engine 'D:\Epic\UE_5.5'` を追加。最後の `UE_SOURCE_OK` と `Saved\Stage1.png` 〜 `Stage3.png` を確認する。画像生成にはCPUを使う。

## 2. UE5で3マップを生成する

エディタを閉じ、同じPowerShellから実行する。

```powershell
.\Tools\windows.ps1 -Godot $godot
```

LevelMeEditorのC++ビルド後、標準のInterchange glTFインポーターとPythonプラグインを使う。ログは `Saved\Logs\LevelMe.log`。成功時は `LEVEL_ME_LEVELS_SAVED` と3個のumapが揃う。Content/ST01は生成専用でGit管理外。既存フォルダーの上書きは拒否する。失敗時はログと手修正を保全して別のクリーンな作業コピーで再実行する。

LevelMe.uproject を開き、コンテンツブラウザの ST01 から次のマップを開いて Play。開始距離4m、1秒で主人公が攻撃、3秒で敵が反撃、4秒で初期位置へ戻ることを確認する。

| 主戦 | マップ | 確認点 |
|---|---|---|
| ST01 | Sanctum | 円窓、主人公の右腕、試練の敵 |
| ST02 | CrimsonEyes | 鉄格子、バルドの両拳 |
| ST03 | NightPredator | 月と街並み、ギルバートの遠隔攻撃姿勢 |

## 3. Niagaraの着弾エフェクト

C++は各命中時に0.12秒のライトを点灯する。Niagaraのバイナリアセットは未作成。エディタ上で次の設定を行うと発生処理に接続される。

1. Content/FX に Niagara System を作り、Simple Sprite Burst相当の単発エミッタを追加。名前は `NS_Impact`。
2. User ParametersにLinear Colorの `Tint` とInt32の `Count` を追加。Spawn Burst InstantaneousのSpawn Countを `User.Count`、Initialize ParticleのColorを `User.Tint` へ接続。
3. CPU Sim、Loop BehaviorはOnce、Lifetimeは0.18〜0.38秒を目安にする。放射状の速度と透明度の減衰を追加し、保存する。連続発生は避ける。
4. 反撃の色が紫・橙・水色、粒子数が通常16、バルドの反撃24になるか確認する。Content/FX はCook対象。

## 4. Androidへ導入する

1. [UE 5.5向けAndroid要件](https://dev.epicgames.com/documentation/en-us/unreal-engine/android-development-requirements-for-unreal-engine?application_version=5.5)を確認。エディタの Platforms → Android からTurnkeyで対応SDK・NDK・JDKを導入し、再起動後にSDKの状態を確認する。
2. ARM64・ASTC対応のテスト端末でUSBデバッグを有効にし、自分のPCの接続を許可。`adb devices` が device を返すことを確認する。
3. エディタを閉じて次を実行する。Saved/Android の生成先にある Install 用バッチで確認用アプリを導入する。公開署名は行わない。

```powershell
.\Tools\windows.ps1 -Godot $godot -PackageAndroid
adb shell pm path com.mackywild.levelmeue
```

4. Flutter側はCIと同じFlutter版、Android SDK、Git Bash、Python 3を用意。`flutter doctor` と `python3 --version` を確認し、Git Bashでリポジトリ直下から実行する。

```bash
export GODOT=/c/Tools/Godot/Godot_v4.5.1-stable_win64_console.exe
bash tool/bootstrap_android.sh
flutter pub get
flutter test test/st01_session_test.dart
flutter run --dart-define=UE_PREVIEW=true
```

5. テスト用セーブのST01〜03主戦で「UE5演出を確認（進行なし）」を押す。機能は標準で非表示。Androidの起動Intentに渡すのは1〜3の番号だけ。別APKのため戻る操作、再起動、端末のメモリ不足時も確認する。起動先が常にST01ならGameActivityまでIntentの extra が渡っているか確認する。UE未導入時は通常戦闘を続行できること、確認前後でHP・ターン・報酬が変わらないことを確認する。
6. Development版で `stat unit` と `stat fps` を使用。各マップで30秒以上、機種・解像度・FPS・フレーム時間・発熱・容量を記録。30FPSが目標。Android用設定は影の解像度上限512、モーションブラー・被写界深度無効。実測に基づく調整は未完了。

## Linuxで素材だけを検証する

```sh
python3 Tools/setup.py --godot /path/to/godot --blender /path/to/blender --preview
python3 Tools/verify.py
```

元のGLBには書き込まない。生成先はSaved/Source。ST01は既存GLBを直接参照。検査対象は戦場の寸法、11ボーン、4秒の長さ、各攻撃の位置、初期位置への復帰。ST01〜03の実際のエディタ内描画と端末検証は別途必要。
