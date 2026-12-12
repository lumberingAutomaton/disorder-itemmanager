#!/bin/sh
# Fail if any addon file reads or writes a global that isn't a known WoW API, Lua library or
# Sediment's own. Catches "local declared below the function that uses it" bugs (twice so far:
# cpuMs in Sort.lua, lastBagUpdate in AutoSort.lua), which the sim misses for files it mocks.
# Usage: sh dev/check_globals.sh   (from the addon folder). Covers the debug addon too when its repo is checked out
# beside this one (../disorder-itemmanager-debug, or wherever DISORDER_DEBUG points). Add new legitimate names to ALLOWED.
ALLOWED="_G bit date error ipairs math next pairs pcall print select string table tonumber tostring type unpack
strtrim tinsert hooksecurefunc debugstack AnchorUtil
C_Container C_Item C_Timer Enum CreateFrame UIParent UISpecialFrames GameTooltip
GameTooltip_AddBlankLineToTooltip GameTooltip_AddInstructionLine GameTooltip_AddNormalLine GameTooltip_AddErrorLine
GameTooltip_SetTitle GameTooltip_Hide HIGHLIGHT_FONT_COLOR SOUNDKIT PlaySound MuteSoundFile UnmuteSoundFile
BagItemAutoSortButton ContainerFrameCombinedBags BagItemSearchBox IsAnyBagOpen GetInventoryItemID
NUM_CONTAINER_FRAMES ContainerFrameContainer OpenAllBags CloseAllBags MainMenuBarBackpackButton GetInventoryItemTexture
C_AddOns GetAddOnMetadata GetCursorInfo ClearCursor GetCursorPosition GetMouseButtonClicked IsMouseButtonDown GetMouseFoci GetMouseFocus
C_TooltipInfo C_Spell GetItemSpell GetSpellDescription GetBuildInfo UnitName GetBattlefieldWinner IsAltKeyDown IsControlKeyDown IsShiftKeyDown InCombatLockdown GetTime GetFramerate debugprofilestop
SlashCmdList SLASH_DISORDERITEMMANAGER1 DisorderItemManagerDB DisorderItemManager DisorderItemManagerDebugDB
StaticPopupDialogs StaticPopup_Show YES NO ACCEPT CANCEL GetCVar GetCVarBool SetCVar"
status=0
DEBUG_DIR=${DISORDER_DEBUG:-../disorder-itemmanager-debug}
DEBUG_FILES=""
if [ -f "$DEBUG_DIR/Disorder_ItemManager_Debug.toc" ]; then
	DEBUG_FILES=$(ls "$DEBUG_DIR"/*.lua)
else
	echo "(debug addon not found at $DEBUG_DIR: checking the Item Manager only)"
fi
for f in *.lua $DEBUG_FILES; do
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
