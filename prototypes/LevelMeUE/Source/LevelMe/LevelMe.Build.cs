using UnrealBuildTool;

public class LevelMe : ModuleRules
{
    public LevelMe(ReadOnlyTargetRules target) : base(target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "Niagara" });
        if (target.Platform == UnrealTargetPlatform.Android)
            PrivateDependencyModuleNames.Add("Launch");
    }
}
