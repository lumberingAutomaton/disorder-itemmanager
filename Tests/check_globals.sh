#!/bin/sh
# Fail if any addon file reads or writes a global that isn't a known WoW API, Lua library or
# Sediment's own. Catches "local declared below the function that uses it" bugs (twice so far:
# cpuMs in Sort.lua, lastBagUpdate in AutoSort.lua), which the sim misses for files it mocks.
# Usage: sh Tests/check_globals.sh   (from the addon folder). Add new legitimate names to ALLOWED.
ALLOWED="_G assert bit date error ipairs math next pairs pcall xpcall print select setmetatable string table tonumber tostring type unpack
strtrim tinsert hooksecurefunc debugstack AnchorUtil
C_Container C_Item C_Timer Enum CreateFrame UIParent UISpecialFrames GameTooltip
GameTooltip_AddBlankLineToTooltip GameTooltip_AddInstructionLine GameTooltip_AddNormalLine GameTooltip_AddErrorLine
GameTooltip_SetTitle GameTooltip_Hide HIGHLIGHT_FONT_COLOR CreateColor SOUNDKIT PlaySound MuteSoundFile UnmuteSoundFile
BagItemAutoSortButton ContainerFrameCombinedBags ContainerFrameItemButtonMixin NEW_ITEM_ATLAS_BY_QUALITY BagItemSearchBox IsAnyBagOpen GetInventoryItemID
NUM_CONTAINER_FRAMES ContainerFrameContainer OpenAllBags CloseAllBags MainMenuBarBackpackButton GetInventoryItemTexture
C_AddOns GetAddOnMetadata GetCursorInfo ClearCursor GetCursorPosition GetMouseButtonClicked IsMouseButtonDown GetMouseFoci GetMouseFocus
C_TooltipInfo C_Spell GetItemSpell GetSpellDescription GetBuildInfo UnitName Constants UnitRace UnitClass UnitFactionGroup UnitSex C_Texture CLASS_ICON_TCOORDS GetBattlefieldWinner IsAltKeyDown IsControlKeyDown IsShiftKeyDown InCombatLockdown GetTime GetFramerate debugprofilestop
SlashCmdList SLASH_DISORDERITEMMANAGER1 DisorderItemManagerDB DisorderItemManager
StaticPopupDialogs StaticPopup_Show YES NO ACCEPT CANCEL GetCVar GetCVarBool SetCVar"
status=0
for f in $(grep -E '\.lua\s*$' Disorder_ItemManager.toc | tr -d '\r'); do
	luac -p "$f" || { status=1; continue; }
	for name in $(luac -p -l "$f" | grep -E '(GET|SET)TABUP.*_ENV' | grep -oE '"[A-Za-z_][A-Za-z_0-9]*"' | tr -d '"' | sort -u); do
		case " $(echo $ALLOWED) " in
			*" $name "*) ;;
			*) echo "$f: unexpected global '$name'"; status=1 ;;
		esac
	done
done
[ $status -eq 0 ] && echo "globals OK"
exit $status
