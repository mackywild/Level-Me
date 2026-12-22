#include "BattleStudyMode.h"
#include "Components/PointLightComponent.h"
#include "Kismet/GameplayStatics.h"
#include "NiagaraFunctionLibrary.h"
#include "NiagaraSystem.h"
#include "NiagaraComponent.h"
#include "TimerManager.h"
#include "Misc/PackageName.h"
#if PLATFORM_ANDROID
#include "Android/AndroidApplication.h"
#endif

IMPLEMENT_PRIMARY_GAME_MODULE(FDefaultGameModuleImpl, LevelMe, "LevelMe");

namespace
{
int32 RequestedStage()
{
#if PLATFORM_ANDROID
    // Only an integer selector crosses the APK boundary. No save data or commands.
    JNIEnv* Env = FAndroidApplication::GetJavaEnv();
    if (!Env) return 0;
    jobject Activity = FAndroidApplication::GetGameActivityThis();
    if (!Activity) return 0;
    jclass ActivityClass = Env->GetObjectClass(Activity);
    jmethodID GetIntent = Env->GetMethodID(ActivityClass, "getIntent", "()Landroid/content/Intent;");
    jobject Intent = Env->CallObjectMethod(Activity, GetIntent);
    Env->DeleteLocalRef(ActivityClass);
    if (!Intent) return 0;
    jclass IntentClass = Env->GetObjectClass(Intent);
    jmethodID Read = Env->GetMethodID(IntentClass, "getIntExtra", "(Ljava/lang/String;I)I");
    jstring Key = Env->NewStringUTF("level_me_stage");
    const int32 Result = Env->CallIntMethod(Intent, Read, Key, 0);
    Env->DeleteLocalRef(Key);
    Env->DeleteLocalRef(IntentClass);
    Env->DeleteLocalRef(Intent);
    if (Env->ExceptionCheck())
    {
        Env->ExceptionClear();
        return 0;
    }
    return Result;
#else
    return 0;
#endif
}
}

ABattleStudyMode::ABattleStudyMode()
{
    DefaultPawnClass = nullptr;
}

void ABattleStudyMode::BeginPlay()
{
    Super::BeginPlay();
    const FString Map = UGameplayStatics::GetCurrentLevelName(this, true);
    const TCHAR* Maps[] = {TEXT("Sanctum"), TEXT("CrimsonEyes"), TEXT("NightPredator")};
    Stage = Map == Maps[2] ? 3 : Map == Maps[1] ? 2 : 1;
    const int32 Requested = RequestedStage();
    if (Map == Maps[0] && (Requested == 2 || Requested == 3))
    {
        const FString Path = FString(TEXT("/Game/ST01/")) + Maps[Requested - 1];
        UGameplayStatics::OpenLevel(this, FName(*Path));
        return;
    }
    if (FPackageName::DoesPackageExist(TEXT("/Game/FX/NS_Impact")))
    {
        Burst = LoadObject<UNiagaraSystem>(nullptr, TEXT("/Game/FX/NS_Impact.NS_Impact"));
    }
    Flash = NewObject<UPointLightComponent>(this);
    Flash->SetMobility(EComponentMobility::Movable);
    Flash->SetCastShadows(false);
    Flash->SetAttenuationRadius(230.f);
    Flash->SetIntensity(0.f);
    Flash->RegisterComponent();
    GetWorldTimerManager().SetTimer(Hits, this, &ABattleStudyMode::Impact, 2.f, true, 1.f);
}

void ABattleStudyMode::Impact()
{
    const FVector Position(0, bCounter ? -169 : 169, bCounter && Stage == 2 ? 35 : 123);
    const FLinearColor Colors[] = {FLinearColor(1,.04f,.02f), FLinearColor(.6f,.13f,1),
        FLinearColor(1,.28f,.02f), FLinearColor(.07f,.65f,1)};
    const auto Tint = Colors[bCounter ? Stage : 0];
    Flash->SetWorldLocation(Position);
    Flash->SetLightColor(Tint, false);
    Flash->SetIntensity(3500.f);
    GetWorldTimerManager().SetTimer(Fade, this, &ABattleStudyMode::EndFlash, .12f);
    if (Burst)
    {
        auto* Effect = UNiagaraFunctionLibrary::SpawnSystemAtLocation(this, Burst,
            Position, FRotator::ZeroRotator, FVector::OneVector, true, false);
        if (Effect)
        {
            Effect->SetVariableLinearColor(TEXT("User.Tint"), Tint);
            Effect->SetVariableInt(TEXT("User.Count"), bCounter && Stage == 2 ? 24 : 16);
            Effect->Activate();
        }
    }
    bCounter = !bCounter;
}

void ABattleStudyMode::EndFlash()
{
    Flash->SetIntensity(0.f);
}
