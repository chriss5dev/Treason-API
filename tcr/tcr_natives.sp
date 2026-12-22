#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <treason>

void TCR_CreateNatives()
{
	//CreateNative("UpdateClientModel", N_UpdateClientModel);
	CreateNative("IsClientSoloCustomRole", N_IsClientSoloCustomRole);
	CreateNative("GetClientRoleName", N_GetClientRoleName);
	CreateNative("ClearCustomRole", N_ClearCustomRole);
	CreateNative("GetCustomRoleIndex", N_GetCustomRoleIndex);
	CreateNative("GetCustomRoleID", N_GetCustomRoleID);
	CreateNative("GetCustomRoleIsConfirmed", N_GetCustomRoleIsConfirmed);
	CreateNative("SetCustomRoleIsConfirmed", N_SetCustomRoleIsConfirmed);
	CreateNative("IsCustomRoleValid", N_IsCustomRoleValid);
	CreateNative("SetClientCustomRole", N_SetClientCustomRole);
	CreateNative("ResetClientCustomRole", N_ResetClientCustomRole);
	CreateNative("GetClientCustomRoleIndex", N_GetClientCustomRoleIndex);
	CreateNative("RegisterCustomRole", N_RegisterCustomRole);
}

/*any N_UpdateClientModel(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	if(client > 0 && client <= MaxClients && IsClientInGame(client))
	{
		int role = GetClientRole(client);
		bool isZombie = IsClientZombie(client);
		if(isZombie)
		{

		}
		switch(role)
		{

		}
	}
}*/

any N_IsClientSoloCustomRole(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	if(client > 0 && client <= MaxClients && IsClientInGame(client))
	{
		//get the CustomRole enum struct data
		CustomRole role;
		role = g_CustomRoles[GetClientCustomRoleIndex(client)];

		if(role.underlyingRole == TR_Solo)
		{return true;}
	}
	return false;
}

any N_GetClientRoleName(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	bool includeCustomRoles = GetNativeCell(2);
	char name[32];
	int size = GetNativeCell(4);
	if(IsClientInGame(client))
	{
		int cr = GetClientCustomRoleIndex(client);
		int role = GetClientRole(client);
		if(includeCustomRoles && IsCustomRoleValid(cr))
		{
			name = g_CustomRoles[cr].displayName;
		}
		else
		{
			switch (role)
			{
				case TR_None: name = "Unassigned";
				case TR_Innocent: name = "Innocent";
				case TR_Traitor: name = "Traitor";
				case TR_Detective: name = "Detective";
				case TR_Doctor: name = "Doctor";
				case TR_Annihilator: name = "Annihilator";
				case TR_Ghost: name = "Ghost";
				case TR_Solo: name = "Independent";
				default: return false;
			}
		}

		SetNativeString(3, name, size);
		return true;
	}
	return false;
}

void N_ClearCustomRole(Handle plugin, int numParams)
{
	int roleIndex = GetNativeCell(1);
	if(IsCustomRoleValid(roleIndex))
	{
		g_CustomRoles[roleIndex].id[0] = '\0';
	}
}

int N_GetCustomRoleIndex(Handle plugin, int numParams)
{
	char id[32];
	if(GetNativeString(1, id, 32) == SP_ERROR_NONE)
	{
		for(int i = 0;i < MAXCUSTOMROLES; i++)
		{
			if(StrEqual(g_CustomRoles[i].id, id, false))
			{
				return i;
			}
		}
	}
	return -1;
}

any N_GetCustomRoleID(Handle plugin, int numParams)
{
	int index = GetNativeCell(1);
	int maxlen = GetNativeCell(3);

	if(IsCustomRoleValid(index))
	{
		SetNativeString(2, g_CustomRoles[index].id, maxlen, true);
		return true;
	}

	return false;
}

any N_GetCustomRoleIsConfirmed(Handle plugin, int numParams)
{
	int index = GetNativeCell(1);

	if(IsCustomRoleValid(index))
	{
		return g_CustomRoles[index].isConfirmed;
	}

	return false;
}

any N_SetCustomRoleIsConfirmed(Handle plugin, int numParams)
{
	int index = GetNativeCell(1);
	bool state = GetNativeCell(2);

	if(IsCustomRoleValid(index))
	{
		g_CustomRoles[index].isConfirmed = state;
		return true;
	}

	return false;
}

any N_IsCustomRoleValid(Handle plugin, int numParams)
{
	int index = GetNativeCell(1);
	if(index > 0 && index < MAXCUSTOMROLES && g_CustomRoles[index].id[0] != '\0')
	{
		return true;
	}
	return false;
}

any N_SetClientCustomRole(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	int customRoleIndex = GetNativeCell(2);
	if(IsCustomRoleValid(customRoleIndex) && client > 0 && IsClientInGame(client))
	{
		g_ClientRoles[client] = customRoleIndex;
		Call_StartForward(g_AssignedCustomRoleForward);
		Call_PushCell(client);
		Call_PushCell(customRoleIndex);
		Call_Finish();
		return true;
	}
	return false;
}

void N_ResetClientCustomRole(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	g_ClientRoles[client] = 0;
}

int N_GetClientCustomRoleIndex(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	return g_ClientRoles[client];
}
