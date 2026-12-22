using UnrealBuildTool;

public class LevelMeTarget : TargetRules
{
    public LevelMeTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_5;
        ExtraModuleNames.Add("LevelMe");
    }
}
