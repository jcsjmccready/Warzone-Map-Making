--Warzone's fixed turn-phase order, used to compare two phases chronologically since EnumValue is just a plain
--integer with no ordering of its own. Deploys and Purchase share the same phase.
TURN_PHASE_ORDER = {
	[WL.TurnPhase.CardsWearOff] = 1,
	[WL.TurnPhase.Discards] = 2,
	[WL.TurnPhase.OrderPriorityCards] = 3,
	[WL.TurnPhase.SpyingCards] = 4,
	[WL.TurnPhase.ReinforcementCards] = 5,
	[WL.TurnPhase.Deploys] = 6,
	[WL.TurnPhase.Purchase] = 6,
	[WL.TurnPhase.BombCards] = 7,
	[WL.TurnPhase.EmergencyBlockadeCards] = 8,
	[WL.TurnPhase.Airlift] = 9,
	[WL.TurnPhase.Gift] = 10,
	[WL.TurnPhase.Attacks] = 11,
	[WL.TurnPhase.BlockadeCards] = 12,
	[WL.TurnPhase.DiplomacyCards] = 13,
	[WL.TurnPhase.SanctionCards] = 14,
	[WL.TurnPhase.ReceiveCards] = 15,
};

---True if phase is the same as, or chronologically after, atOrAfterPhase.
---@param phase EnumTurnPhase | nil
---@param atOrAfterPhase EnumTurnPhase
---@return boolean
function IsTurnPhaseAtOrAfter(phase, atOrAfterPhase)
	local phaseIndex = phase ~= nil and TURN_PHASE_ORDER[phase] or nil;
	local atOrAfterPhaseIndex = TURN_PHASE_ORDER[atOrAfterPhase];
	if (phaseIndex == nil or atOrAfterPhaseIndex == nil) then return false; end
	return phaseIndex >= atOrAfterPhaseIndex;
end

---@class PhaseDeferredAction
---@field TargetPhase EnumTurnPhase
---@field HasRun boolean

---Creates a new PhaseDeferredAction targeting targetPhase, not yet run.
---@param targetPhase EnumTurnPhase
---@return PhaseDeferredAction
function NewPhaseDeferredAction(targetPhase)
	return { TargetPhase = targetPhase, HasRun = false };
end

---Call from Server_AdvanceTurn_Order for every order. Returns true exactly once per turn - the first time an
---order's own phase reaches or passes deferredAction.TargetPhase - and marks deferredAction as run. The call
---site is responsible for performing the deferred action when this returns true.
---@param deferredAction PhaseDeferredAction
---@param order GameOrder
---@return boolean shouldRunNow
function ShouldRunPhaseDeferredActionNow(deferredAction, order)
	if (deferredAction.HasRun) then return false; end
	if (not IsTurnPhaseAtOrAfter(order.OccursInPhase, deferredAction.TargetPhase)) then return false; end

	deferredAction.HasRun = true;
	return true;
end

---Call from Server_AdvanceTurn_End as the fallback. Returns true if deferredAction never ran during the order
---loop this turn, marking it as run so it's a one-shot.
---@param deferredAction PhaseDeferredAction
---@return boolean shouldRunNow
function ShouldRunPhaseDeferredActionAtEndOfTurn(deferredAction)
	if (deferredAction.HasRun) then return false; end
	deferredAction.HasRun = true;
	return true;
end
