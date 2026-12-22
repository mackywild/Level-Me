using UnrealBuildTool;

public class LevelMeEditorTarget : TargetRules
{
    public LevelMeEditorTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_5;
        ExtraModuleNames.Add("LevelMe");
    }
}
