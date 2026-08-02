// Logic/AutoAudit.as - Multi-club "audit + apply" sweep.
// Chains the existing per-club DoBulkAudit / DoBulkApply across a saved list of clubs so the
// whole daily routine can be kicked off once (game must be open for the Nadeo session).

namespace AutoAudit {
    string StoragePath() { return IO::FromStorageFolder("auto_audit_clubs.json"); }

    void EnsureLoaded() {
        if (!State::autoAuditListLoaded) Load();
    }

    void Load() {
        // Loads the remembered selection (which clubs were ticked last time). No hardcoded seed,
        // so it's shareable - each user ticks their own clubs and the choice persists.
        State::autoAuditClubIds.RemoveRange(0, State::autoAuditClubIds.Length);
        string p = StoragePath();
        if (IO::FileExists(p)) {
            Json::Value@ j = Json::FromFile(p);
            if (j !is null && j.GetType() == Json::Type::Array) {
                for (uint i = 0; i < j.Length; i++) {
                    if (j[i].GetType() == Json::Type::String) {
                        State::autoAuditClubIds.InsertLast(uint(Text::ParseInt(string(j[i]))));
                    } else if (j[i].GetType() == Json::Type::Number) {
                        State::autoAuditClubIds.InsertLast(uint(j[i]));
                    }
                }
            }
        }
        State::autoAuditListLoaded = true;
    }

    void Save() {
        // Store IDs as strings - string Add + tostring are the proven idioms in this codebase.
        Json::Value@ arr = Json::Array();
        for (uint i = 0; i < State::autoAuditClubIds.Length; i++) arr.Add(tostring(State::autoAuditClubIds[i]));
        Json::ToFile(StoragePath(), arr);
    }

    bool Contains(uint id) {
        for (uint i = 0; i < State::autoAuditClubIds.Length; i++) if (State::autoAuditClubIds[i] == id) return true;
        return false;
    }
    void Add(uint id) { if (!Contains(id)) { State::autoAuditClubIds.InsertLast(id); Save(); } }
    void Remove(uint id) {
        for (uint i = 0; i < State::autoAuditClubIds.Length; i++) {
            if (State::autoAuditClubIds[i] == id) { State::autoAuditClubIds.RemoveAt(i); Save(); return; }
        }
    }

    Club@ FindClub(uint id) {
        for (uint i = 0; i < State::MyClubs.Length; i++) {
            if (State::MyClubs[i].Id == id) return State::MyClubs[i];
        }
        return null;
    }
    string ClubName(uint id) {
        Club@ c = FindClub(id);
        return c is null ? ("Club " + id) : c.Name;
    }

    // Select a club (mirrors the Clubs-tab combo) and wait for its activities to (re)load.
    bool SelectAndLoad(uint id) {
        Club@ c = FindClub(id);
        if (c is null) return false;
        @State::SelectedClub = c;
        State::clubTag = c.Tag;
        State::clubDescription = c.Description;
        State::clubPublic = c.Public;
        State::isInitialised = false;
        State::bulkAuditComplete = false;
        State::bulkAuditInProgress = false;
        @State::TargetActivity = null;
        AuditCache::Init();
        startnew(RefreshActivities);
        sleep(600); // give RefreshActivities time to set the in-progress flag
        uint64 t0 = Time::Now;
        while (State::refreshingActivities && Time::Now < t0 + 120000) yield();
        return State::SelectedClub !is null && State::SelectedClub.Id == id;
    }

    void Cancel() { State::autoAuditRunning = false; }

    // Audit + auto-apply the currently selected club only (one-click convenience).
    void RunCurrent() {
        if (State::autoAuditRunning || State::bulkAuditInProgress || State::SelectedClub is null) return;
        State::autoAuditRunning = true;
        string nm = State::SelectedClub.Name;
        State::autoAuditProgress = 0.0f;
        State::autoAuditStatus = nm + " - auditing...";

        startnew(DoBulkAudit);
        sleep(400);
        uint64 tA = Time::Now;
        while (State::bulkAuditInProgress && Time::Now < tA + 1800000) yield();

        if (State::bulkAuditComplete && State::bulkAuditUpdatesAvailable > 0) {
            State::autoAuditStatus = nm + " - applying " + State::bulkAuditUpdatesAvailable + "...";
            startnew(DoBulkApply);
            sleep(400);
            uint64 tB = Time::Now;
            while (State::bulkAuditInProgress && Time::Now < tB + 1800000) yield();
        }

        State::autoAuditProgress = 1.0f;
        State::autoAuditStatus = "";
        State::autoAuditRunning = false;
    }

    void RunAll() {
        if (State::autoAuditRunning) return;
        EnsureLoaded();
        if (State::MyClubs.Length == 0) {
            UI::ShowNotification("Auto-Audit", "Clubs aren't loaded yet - open the Clubs tab first.", vec4(0.8, 0.4, 0.1, 1), 6000);
            return;
        }
        if (State::autoAuditClubIds.Length == 0) {
            UI::ShowNotification("Auto-Audit", "No clubs configured.", vec4(0.8, 0.4, 0.1, 1), 5000);
            return;
        }

        State::autoAuditRunning = true;
        uint n = State::autoAuditClubIds.Length;
        uint audited = 0, applied = 0, skipped = 0;

        for (uint i = 0; i < n; i++) {
            if (!State::autoAuditRunning) break; // user pressed Stop
            uint id = State::autoAuditClubIds[i];
            string nm = ClubName(id);
            State::autoAuditProgress = float(i) / float(n);
            State::autoAuditStatus = "(" + (i + 1) + "/" + n + ") " + nm + " - loading...";

            if (!SelectAndLoad(id)) {
                skipped++;
                State::autoAuditStatus = "(" + (i + 1) + "/" + n + ") " + nm + " - skipped (not found / not managed)";
                yield();
                continue;
            }

            // Audit all subscriptions in this club.
            State::autoAuditStatus = "(" + (i + 1) + "/" + n + ") " + nm + " - auditing...";
            startnew(DoBulkAudit);
            sleep(400); // let DoBulkAudit flip bulkAuditInProgress on
            uint64 tA = Time::Now;
            while (State::bulkAuditInProgress && Time::Now < tA + 1800000) yield(); // up to 30 min/club
            audited++;

            // Apply if enabled and there are pending changes.
            if (State::autoAuditApply && State::bulkAuditComplete && State::bulkAuditUpdatesAvailable > 0) {
                uint upd = State::bulkAuditUpdatesAvailable;
                State::autoAuditStatus = "(" + (i + 1) + "/" + n + ") " + nm + " - applying " + upd + " update(s)...";
                startnew(DoBulkApply);
                sleep(400);
                uint64 tB = Time::Now;
                while (State::bulkAuditInProgress && Time::Now < tB + 1800000) yield();
                applied++;
            }
            yield();
        }

        State::autoAuditProgress = 1.0f;
        State::autoAuditStatus = "Done - audited " + audited + ", applied " + applied
            + (skipped > 0 ? (", skipped " + skipped) : "") + ".";
        State::autoAuditRunning = false;
    }
}
