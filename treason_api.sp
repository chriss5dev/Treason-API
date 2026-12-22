#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <dhooks>
#include <treason>
#define TAPI_VERSION "2.0"
#define TAPI_VERSION_INT 020000

//global state
int g_PlayerResourceEntity = -1;
int g_DetectiveIndex = -1;
int g_DoctorIndex = -1;
bool g_IsCarnage = false;
bool g_IsCarnagePreRound = false;
bool g_HasPseudoOverride[MAXPLAYERS + 1];
int g_PseudoOverride[MAXPLAYERS + 1];

#include "tapi/tapi_sdk.sp"
#include "tapi/tapi_convars.sp"
#include "treason_customroles.sp"
#include "tapi/tapi_natives.sp"
#include "tapi/tapi_anticrash.sp"
#include "tapi/tapi_forwards.sp"
#include "tapi/tapi_events.sp"
#include "tapi/tapi_cmds.sp"
 
public Plugin myinfo =
{
	name = "Treason API",
	author = "chriss5",
	description = "A set of abstractions that make it significantly easier to write SourceMod plugins for Klaus Veen's Treason.",
	version = TAPI_VERSION,
	url = "https://github.com/chriss5dev/Treason-API"
};

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	RegPluginLibrary("TAPI");
	CreateNatives();
	TCR_CreateNatives();
	
	return APLRes_Success;
}

public void OnPluginStart()
{
	SDKSetup();
	HookEvents();
	CreateConVars();
	RegisterCommands();
	PrintToServer("[TAPI] Treason API Loaded! Version %s", TAPI_VERSION);
	TCR_OnPluginStart();
}