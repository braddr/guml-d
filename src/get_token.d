module get_token;

import etc.c.curl;
import std.json;
import string_utils : Data, writelog;

CURL *curl = null;

//version = LOG;

// 0 == url
// 1 == code
// 2 == client_id
// 3 == client_secret
// 4 == redirect_uri
// 5 == grant_type
char *guml_get_token (Data *out_string, const ref Data[] args)
{
    import string_utils : create_string, add_string;
    import hash_table : insert_hash, calc_hash;

    if (args.length != 6)
        return cast(char*)"\\get_token requires 6 parameters";

    string responsepayload;
    string[] responseheaders;

    long rc = runCurlMethod(args[0], "", "", "", [args[1], args[2], args[3], args[4], args[5]], ["Content-type: application/x-www-form-urlencoded"], responsepayload, responseheaders);
    //writelog("runCurlMethod responsepayload = %*s", cast(int)responsepayload.length, responsepayload.ptr);

    if (rc == 200)
    {
        add_string(out_string, responsepayload);
        return null;
    }
    else
    {
        // TODO: what do I want to capture from the error results?
        writelog("runCurlMethod rc = %d", rc);
        writelog("responsepayload = %.*s", cast(int)responsepayload.length, responsepayload.ptr);
        insert_hash(create_string("get_token_error"), create_string(responsepayload), calc_hash("get_token_error"), 0);
        add_string(out_string, responsepayload);
        return null; //cast(char*)"\\get_token request didn't return a 200";
    }
}

string LOGNAME = "/tmp/runCurlMethod.txt";

long runCurlMethod(const(Data) url, string user, string passwd, string requestpayload, const(Data[]) queryparameters, string[] requestheaders, ref string responsepayload, ref string[] responseheaders) @trusted
{
    import std.stdio : File;
    import std.string : toStringz;

    responsepayload = "";
    responseheaders = [];

    if (!curl)
    {
        curl = curl_easy_init();
        if (!curl)
        {
            responsepayload = "\\get_token unable to initialize CURL";
            return 500;
        }
    }

    auto fp = File(LOGNAME, "a+");

    curl_easy_reset(curl);

    string post = "";
    foreach(const(Data) param; queryparameters)
    {
        if (!post.length == 0)
            post ~= "&";
        post ~= param.asString;
    }
    version(LOG) writelog("runCurlMethod: '%.*s'", cast(int)post.length, post.ptr);

    curl_easy_setopt(curl, CurlOption.post, 1L);
    curl_easy_setopt(curl, CurlOption.postfields, post.ptr);
    curl_easy_setopt(curl, CurlOption.postfieldsize, post.length);
    curl_easy_setopt(curl, CurlOption.forbid_reuse, 1L);

    string USERAGENT = "Auto-Tester. https://auto-tester.puremagic.com/  contact: braddr@puremagic.com";
    curl_easy_setopt(curl, CurlOption.useragent, toStringz(USERAGENT));

    if (user && passwd)
    {
        curl_easy_setopt(curl, CurlOption.httpauth, CurlAuth.basic);
        curl_easy_setopt(curl, CurlOption.username, toStringz(user));
        curl_easy_setopt(curl, CurlOption.password, toStringz(passwd));
    }
    else
        curl_easy_setopt(curl, CurlOption.httpauth, CurlAuth.none);

    version(LOG) writelog("  request:");
    curl_slist* curl_request_headers;
    foreach (h; requestheaders)
    {
        version(LOG) writelog("  header: '%.*s'", cast(int)h.length, h.ptr);
        curl_request_headers = curl_slist_append(curl_request_headers, toStringz(h));
    }
    curl_easy_setopt(curl, CurlOption.httpheader, curl_request_headers);

    curl_easy_setopt(curl, CurlOption.writefunction, &handleBodyData);
    curl_easy_setopt(curl, CurlOption.file, &responsepayload);

    curl_easy_setopt(curl, CurlOption.headerfunction, &handleHeaderData);
    curl_easy_setopt(curl, CurlOption.writeheader, &responseheaders);

    curl_easy_setopt(curl, CurlOption.stderr, fp.getFP());
    curl_easy_setopt(curl, CurlOption.verbose, 1L);

    curl_easy_setopt(curl, CurlOption.url, url.asCharStar);
    CURLcode res = curl_easy_perform(curl);

    if (res != 0) writelog("  result: %d", res);

    version (LOG)
    {
        writelog("  responseheaders.length: %d", responseheaders.length);
        foreach(h; responseheaders)
        {
            //h = chomp(h);
            writelog("  header: '%.*s'", cast(int)h.length, h.ptr);
        }
        writelog("  body: '%.*s'", cast(int)responsepayload.length, responsepayload.ptr);
    }

    curl_slist_free_all(curl_request_headers);
    curl_request_headers = null;
    curl_easy_setopt(curl, CurlOption.httpheader, curl_request_headers);

    fp.flush();
    fp.close();
    curl_easy_setopt(curl, CurlOption.stderr, 0);

    long responseCode;
    curl_easy_getinfo(curl, CurlInfo.response_code, &responseCode);

    return responseCode;
}

extern(C) size_t handleBodyData(char *ptr, size_t size, size_t nmemb, void *userdata)
{
    auto payload = cast(string*)userdata;

    *payload ~= cast(string)(ptr[0 .. size*nmemb].idup);

    return size*nmemb;
}

extern(C) size_t handleHeaderData(char *ptr, size_t size, size_t nmemb, void *userdata)
{
    import std.string : chomp;

    auto payload = cast(string[]*)userdata;

    *payload ~= chomp(cast(string)(ptr[0 .. size*nmemb].idup));

    return size*nmemb;
}
