void KickFakeClients()
{
    for (int i = 1; i <= MaxClients; i++)
    {
        if (IsClientConnected(i) && IsFakeClient(i) && !IsClientInKickQueue(i))
            KickClientEx(i, "Kicked by TAPI anti-crash");
    }
}

int ClientCount()
{
    int result;
    for (int i = 1; i <= MaxClients; i++)
    {
        if (IsClientConnected(i) && !IsFakeClient(i))
            result++;
    }
    return result;
}

public void OnMapEnd()
{
    KickFakeClients();
}

public void OnMapInit()
{
    KickFakeClients();
}
