// State.as - Global state container to prevent circular dependencies
// Following the State Container Pattern

namespace State {
    // Selection State
    Club@ SelectedClub;
    Activity@[] ClubActivities;
    Club@[] MyClubs;
    Activity@ PersonalTracksProxy;

    // Refresh State
    bool refreshingClubs = false;
    bool refreshingActivities = false;
    uint lastClubRefresh = 0;
    uint lastActivityRefresh = 0;
    const uint REFRESH_COOLDOWN = 10000; // 10 seconds
    bool isInitialised = false; // Tracks eager loading for the current club session

    // Branding State (Current values for the selected club)
    string clubTag, clubDescription;
    bool clubPublic;

    // TMX / Curation State
    TmxSearchFilters tmxFilters;
    TmxMap@[] tmxSearchResults;
    bool[] tmxSelected;
    TmxMap@[] tmxBrowseCache; // Full result set for client-side pagination (slow combo only)
    bool tmxBrowseCacheExhausted = false;      // True when TMX confirmed no more results (short page returned)
    bool tmxBrowseCacheExtensionFailed = false; // True when the extension request timed out (transient - retry by hitting Search)
    Activity@ TargetActivity;
    bool searchInProgress = false;
    bool bulkAuditInProgress = false;
    bool bulkAuditComplete = false; // Flag to show "Apply All"
    uint bulkAuditUpdatesAvailable = 0; // Number of activities with changes
    string bulkAuditStatus = "";
    float bulkAuditProgress = 0.0f;

    // Auto-Audit (multi-club sweep: select -> bulk audit -> bulk apply, per club)
    bool autoAuditRunning = false;
    string autoAuditStatus = "";
    float autoAuditProgress = 0.0f;
    uint[] autoAuditClubIds;        // configured clubs to sweep, in order
    bool autoAuditListLoaded = false;
    bool autoAuditApply = true;     // auto-apply changes after each club's audit


    // Local Maps State
    LocalMap@[] LocalMaps;
    bool refreshingLocalMaps = false;
    uint localMapsCount = 0;
    string localMapTargetListId = "";

    // Smart-include pagination state (normal path only)
    // Tracks the actual number of override maps shown so far, so page N+1 knows exactly
    // how many TMX positions to skip back to avoid duplicates or gaps.
    int cumulativeSmartCount = 0;
    int lastSmartCountPage = 0;

    // Pending TOTD sync (staged here to avoid passing strings via ref@ in startnew)
    string pendingTotdSyncUid = "";
    uint pendingTotdSyncClubId = 0;

    // Modal Buffers (Avoid passing strings/arrays via ref@ in startnew)
    string nextActivityName = "New Folder";
    bool nextActivityActive = true;
    uint[] reorderIds;
    uint64 lastActionTime = 0;
    uint nextRoomMirrorCampaignId = 0;

    // List Management State
    TmxMap@[] Favorites;
    TmxMap@[] PlayLater;
    string[] CustomListNames;
    TmxMap@[] CustomListMaps; // Maps in the currently selected custom list
    string SelectedListId = "";
    string SelectedListType = ""; // "favorites", "playlater", "custom"
    bool refreshingLists = false;
}
