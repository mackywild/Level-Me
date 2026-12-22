# LEVEL ME / UE5 ST01

UE 5.5 を仮の対象にしたコンテンツ専用プロジェクト。廃聖堂で主人公が踏み込み、試練の敵が反撃する4秒間の動きを検証する。戦闘入力・報酬・セーブ・Android接続はまだ含まない。

![Blenderでの素材検証](../../docs/images/ue-source-contact.png)

画像は書き出したGLBをBlender 4.3.2で再読込した結果。UEでの読み込み、描画とパッケージ化は未検証。

## 再現手順

このディレクトリで実行する。Python 3とBlender 4.3.2を使用。BlenderがPATHにない場合は `--blender` で実行ファイルを指定する。

```sh
python3 Tools/setup.py --preview
```

既存の `../level-me-3d` の主人公と試練の敵から、各11ボーン、30fps、4秒のアニメーション付きGLBを `Saved/Source` に生成する。再読込時に身長、骨数、開始位置、踏み込み位置、ループの終点を検証し、`Saved/Contact.png` に接触時の画像を出力する。元のGLBは変更しない。

## Unreal Editor

UE 5.5 と標準のInterchange glTFインポーターが使える環境で、エディタを閉じて以下を実行する。Windowsでは UnrealEditor.exe のパスを指定する。

```sh
python3 Tools/setup.py --editor "$UE_ROOT/Engine/Binaries/Linux/UnrealEditor"
```

このコマンドもGLBを生成する。UEのPythonスクリプトが廃聖堂と両者を読み込み、照明と戦闘カメラを配置する。生成先は `Content/ST01`。既存フォルダーがあれば停止する。生成物はGit管理外のため、手修正は別フォルダーに保存する。失敗時は `Saved/Logs/LevelMe.log` を確認し、再生成には別のクリーンな作業コピーを使う。

成功時は `LevelMe.uproject` から `/Game/ST01/Sanctum` を開き Play で確認する。開始時の距離4m、1秒後の主人公の攻撃、3秒後の敵の反撃、4秒後の初期姿勢、円窓が背後に見える構図を確認する。次にAndroid向けの描画負荷・容量とFlutter側の確定結果を使う戦闘再生を検証する。
