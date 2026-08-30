// Compatibility helpers for Openplanet API changes.
//
// Openplanet 1.29.14 moved string::Join / string::Repeat into the Text
// namespace. JoinStrings is implemented locally so the plugin compiles on
// both the old and new runtimes.

string JoinStrings(const array<string>&in parts, const string&in sep)
{
    string result;
    for (uint i = 0; i < parts.Length; i++) {
        if (i > 0) result += sep;
        result += parts[i];
    }
    return result;
}
