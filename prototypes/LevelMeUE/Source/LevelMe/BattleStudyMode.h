#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "BattleStudyMode.generated.h"

class UNiagaraSystem;

UCLASS()
class ABattleStudyMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    ABattleStudyMode();
    virtual void BeginPlay() override;

private:
    void Impact();
    void EndFlash();

    UPROPERTY()
    TObjectPtr<UNiagaraSystem> Burst;

    UPROPERTY()
    TObjectPtr<class UPointLightComponent> Flash;

    FTimerHandle Hits;
    FTimerHandle Fade;
    bool bCounter = false;
    int32 Stage = 1;
};
