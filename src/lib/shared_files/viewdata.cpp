/**
 * Viewdata implementation for the Miniware M2009 Modem Cartridge / Viditel Modem Emulator.
 * 
 * Author: Bart Eversdijk
 *
 */
#define ENABLE_LOG_VIEWDATA 1
#include "config.h"

#include <algorithm>
#include <cctype>

#if defined(M2009EMULATOR)
#include <LEAmDNS.h>
#include "network.h"
#elif defined(VIEWDATAEMULATOR)
#include <ESPmDNS.h>
#endif

#include "wifi-portal.h"
#include "internal-pages.h"
#include "teletext-proxy.h"
#include "viewdata.h"


// External network connection status
WiFiClient serverClient;

std::string viewdataHost = "";
std::string fullUrl = "";
int viewdataPort = 80;
int iGoodbyeStrIndex = 0;

connectionStatus viewdataStatus = connectionStatus::IDLE;
size_t viewdataConnectionTimer = 0;

std::string GoodByStr = "NO CARRIER";

#if defined(M2009EMULATOR)
static volatile bool viewdataMdnsNeedsLookup = false;
static bool viewdataMdnsLookupPending = false;
static bool viewdataMdnsLookupResolved = false;
static unsigned long viewdataMdnsLookupDeadline = 0;
static std::string viewdataMdnsRequestedHost;
static MDNSResponder::hMDNSServiceQuery viewdataHttpQuery = nullptr;
static MDNSResponder::hMDNSServiceQuery viewdataServiceQuery = nullptr;
#endif

void parseUrl(const std::string& url, std::string& outHost, int& outPort, int defaultPort = 80) {
    std::string temp = url;
    
    size_t protocolPos = temp.find("://");
    if (protocolPos != std::string::npos) {
        temp = temp.substr(protocolPos + 3);
    }
    size_t slashPos = temp.find('/');
    if (slashPos != std::string::npos) {
        temp = temp.substr(0, slashPos);
    }
    size_t colonPos = temp.find(':');
    if (colonPos != std::string::npos) {
        outHost = temp.substr(0, colonPos);
        std::string portStr = temp.substr(colonPos + 1);
        
        char *end = nullptr;
        long value = strtol(portStr.c_str(), &end, 10);
        outPort = (end != portStr.c_str() && value > 0 && value <= 65535) ? (int)value : defaultPort;
    } else {
        outHost = temp;
        outPort = defaultPort;
    }
}

bool urlHasExplicitPort(const std::string& url)
{
    const size_t protocolEnd = url.find("://");
    const size_t authorityStart = protocolEnd == std::string::npos ? 0 : protocolEnd + 3;
    const size_t colon = url.find(':', authorityStart);
    const size_t authorityEnd = url.find_first_of("/?#", authorityStart);
    return colon != std::string::npos &&
           (authorityEnd == std::string::npos || colon < authorityEnd);
}

static std::string normalizeMdnsHostname(std::string hostname)
{
    std::transform(hostname.begin(), hostname.end(), hostname.begin(), [](unsigned char character) {
        return static_cast<char>(std::tolower(character));
    });
    while (!hostname.empty() && hostname.back() == '.') {
        hostname.pop_back();
    }
    return hostname;
}

static bool sameMdnsHostname(const std::string& first, const std::string& second)
{
    const std::string normalizedFirst = normalizeMdnsHostname(first);
    const std::string normalizedSecond = normalizeMdnsHostname(second);
    if (normalizedFirst == normalizedSecond) {
        return true;
    }

    const std::string localSuffix = ".local";
    const std::string firstShort = normalizedFirst.size() > localSuffix.size() &&
            normalizedFirst.compare(normalizedFirst.size() - localSuffix.size(), localSuffix.size(), localSuffix) == 0
        ? normalizedFirst.substr(0, normalizedFirst.size() - localSuffix.size())
        : normalizedFirst;
    const std::string secondShort = normalizedSecond.size() > localSuffix.size() &&
            normalizedSecond.compare(normalizedSecond.size() - localSuffix.size(), localSuffix.size(), localSuffix) == 0
        ? normalizedSecond.substr(0, normalizedSecond.size() - localSuffix.size())
        : normalizedSecond;
    return firstShort == secondShort;
}

#if defined(M2009EMULATOR)
static void onViewdataMdnsServiceAnswer(const MDNSResponder::MDNSServiceInfo& serviceInfo,
                                        MDNSResponder::AnswerType answerType,
                                        bool setContent)
{
    (void)answerType;
    MDNSResponder::MDNSServiceInfo& answer =
        const_cast<MDNSResponder::MDNSServiceInfo&>(serviceInfo);
    if (!setContent || viewdataMdnsLookupResolved || !answer.hostDomainAvailable() ||
        !answer.hostPortAvailable() || !answer.IP4AddressAvailable()) {
        return;
    }

    const char* serviceHost = answer.hostDomain();
    const uint16_t servicePort = answer.hostPort();
    if (serviceHost == nullptr || servicePort == 0 ||
        !sameMdnsHostname(serviceHost, viewdataMdnsRequestedHost)) {
        return;
    }

    viewdataPort = servicePort;
    const std::vector<IPAddress> addresses = answer.IP4Adresses();
    if (addresses.empty()) {
        return;
    }
    const String addressText = addresses.front().toString();
    viewdataHost = addressText.c_str();
    viewdataMdnsLookupResolved = true;
    LOG("DNS-SD resolved Viewdata service %s to %s:%u",
        viewdataMdnsRequestedHost.c_str(), viewdataHost.c_str(), viewdataPort);
}

void beginViewdataMdnsLookup()
{
    if (!viewdataMdnsNeedsLookup) {
        return;
    }

    viewdataMdnsNeedsLookup = false;
    viewdataMdnsLookupResolved = false;
    viewdataMdnsLookupPending = true;
    viewdataMdnsLookupDeadline = millis() + 8000;
    viewdataMdnsRequestedHost = normalizeMdnsHostname(viewdataHost);
    viewdataHttpQuery = MDNS.installServiceQuery("http", "tcp", onViewdataMdnsServiceAnswer);
    viewdataServiceQuery = MDNS.installServiceQuery("viewdata", "tcp", onViewdataMdnsServiceAnswer);
    LOG("Starting asynchronous DNS-SD lookup for Viewdata host %s",
        viewdataMdnsRequestedHost.c_str());
}

static bool finishViewdataMdnsLookup()
{
    if (viewdataHttpQuery != nullptr) {
        MDNS.removeServiceQuery(viewdataHttpQuery);
        viewdataHttpQuery = nullptr;
    }
    if (viewdataServiceQuery != nullptr) {
        MDNS.removeServiceQuery(viewdataServiceQuery);
        viewdataServiceQuery = nullptr;
    }
    viewdataMdnsLookupPending = false;
    return viewdataMdnsLookupResolved;
}
#endif

static bool resolveMdnsService(const std::string& requestedHost, const char* service,
                               std::string& outHost, int& outPort)
{
#if defined(M2009EMULATOR)
    constexpr uint8_t queryAttempts = 2;
    for (uint8_t attempt = 0; attempt < queryAttempts; ++attempt) {
        const uint32_t answerCount = MDNS.queryService(service, "tcp");
        LOG("DNS-SD _%s._tcp attempt %u for %s returned %u result(s)",
            service, attempt + 1, requestedHost.c_str(), answerCount);
        for (uint32_t answerIndex = 0; answerIndex < answerCount; ++answerIndex) {
            const char* answerHostname = MDNS.answerHostname(answerIndex);
            const uint16_t servicePort = MDNS.answerPort(answerIndex);
            LOG("DNS-SD result %u: %s:%u", answerIndex,
                answerHostname == nullptr ? "(no hostname)" : answerHostname, servicePort);
            if (answerHostname == nullptr || !sameMdnsHostname(answerHostname, requestedHost)) {
                continue;
            }

            if (servicePort > 0) {
                outPort = servicePort;
                const IPAddress serviceAddress = MDNS.answerIP(answerIndex);
                if (serviceAddress != IPAddress(0, 0, 0, 0)) {
                    const String addressText = serviceAddress.toString();
                    outHost = addressText.c_str();
                }
                MDNS.removeQuery();
                return true;
            }
        }
        MDNS.removeQuery();

        if (attempt + 1 < queryAttempts) {
            delay(100);
        }
    }
#else
    constexpr uint8_t queryAttempts = 2;
    for (uint8_t attempt = 0; attempt < queryAttempts; ++attempt) {
        const int answerCount = MDNS.queryService(service, "tcp");
        LOG("DNS-SD _%s._tcp attempt %u for %s returned %d result(s)",
            service, attempt + 1, requestedHost.c_str(), answerCount);
        for (int answerIndex = 0; answerIndex < answerCount; ++answerIndex) {
            const String answerHostname = MDNS.hostname(answerIndex);
            const uint16_t servicePort = MDNS.port(answerIndex);
            LOG("DNS-SD result %d: %s:%u", answerIndex,
                answerHostname.length() == 0 ? "(no hostname)" : answerHostname.c_str(), servicePort);
            if (answerHostname.length() == 0 || !sameMdnsHostname(answerHostname.c_str(), requestedHost)) {
                continue;
            }

            if (servicePort > 0) {
                outPort = servicePort;
                const IPAddress serviceAddress = MDNS.address(answerIndex);
                if (serviceAddress != IPAddress(0, 0, 0, 0)) {
                    const String addressText = serviceAddress.toString();
                    outHost = addressText.c_str();
                }
                return true;
            }
        }

        if (attempt + 1 < queryAttempts) {
            delay(100);
        }
    }
#endif
    return false;
}

void parseUrlWithMdnsService(const std::string& url, const char* service,
                             std::string& outHost, int& outPort, int defaultPort,
                             const char* fallbackService)
{
    parseUrl(url, outHost, outPort, defaultPort);
    if (urlHasExplicitPort(url)) {
        return;
    }

    const std::string requestedHost = normalizeMdnsHostname(outHost);
    if (requestedHost.size() <= 6 ||
        requestedHost.compare(requestedHost.size() - 6, 6, ".local") != 0) {
        return;
    }

    if (!resolveMdnsService(requestedHost, service, outHost, outPort) && fallbackService != nullptr) {
        resolveMdnsService(requestedHost, fallbackService, outHost, outPort);
    }
}

void disconnectViewdata()
{
    // Implementation for disconnecting the viewdata connection
    LOGVD("Disconnecting from viewdata server");
    if (serverClient.connected()) {
        serverClient.stop();
    } 
    char buf[] = "\n\r  CARRIER LOST  \n";
    for (size_t i = 0; i < sizeof(buf) - 1; ++i) {
        handleSendByte(buf[i]);
    }
    viewdataStatus = connectionStatus::DISCONNECTING;
    viewdataConnectionTimer = millis() + 2000;
    disconnect();
}

void startViewdataConnection(int serverId)
{
    // Implementation for starting a viewdata connection
    if (serverId < 0 || serverId >= MAX_PHONEBOOK_ITEMS || phonebook[serverId].type != ServerType::VIEWDATA) {
        LOGVD("Invalid server ID: %d", serverId);
        teletextInfoPage(ERROR_PAGE_TITLE, "Onbekende server ID", "Maak een nieuwe keuze aub");
        return;
    }

    fullUrl = std::string(phonebook[serverId].url);
    parseUrl(fullUrl, viewdataHost, viewdataPort, 80);
    const std::string normalizedHost = normalizeMdnsHostname(viewdataHost);
    const bool needsMdnsLookup = !urlHasExplicitPort(fullUrl) && normalizedHost.size() > 6 &&
        normalizedHost.compare(normalizedHost.size() - 6, 6, ".local") == 0;
    teletextInfoPage(CONNECTING_TITLE, phonebook[serverId].name,
                     needsMdnsLookup ? "DNS-SD service zoeken..." : fullUrl.c_str());
    LOGVD("Starting viewdata connection to: %s", fullUrl.c_str());
    

    iGoodbyeStrIndex = 0;

    // Tell that the next poll we want to start a viewdata connection
    // In between we inform the user that we are connecting to the teletext server
    // Let DNS-SD finish before connecting to a local service.
    viewdataConnectionTimer = needsMdnsLookup ? millis() : millis() + 3000;

    setConnectionType(connectionType::VIEWDATA);
    viewdataStatus = connectionStatus::CONNECTING;
#if defined(M2009EMULATOR)
    markInternalMenuDialout();
    if (needsMdnsLookup) {
        viewdataMdnsNeedsLookup = true;
        beginViewdataMdnsLookup();
    }
#endif
}

bool openViewdataConnection(std::string url)
{
#if defined(M2009EMULATOR)
    parseUrl(url, viewdataHost, viewdataPort, 80);
    const std::string normalizedHost = normalizeMdnsHostname(viewdataHost);
    if (!urlHasExplicitPort(url) && normalizedHost.size() > 6 &&
        normalizedHost.compare(normalizedHost.size() - 6, 6, ".local") == 0) {
        viewdataMdnsNeedsLookup = true;
        viewdataStatus = connectionStatus::CONNECTING;
        viewdataConnectionTimer = millis();
        beginViewdataMdnsLookup();
        LOGVD("Starting asynchronous Viewdata service discovery for %s", viewdataHost.c_str());
        return true;
    }
#endif
    parseUrlWithMdnsService(url, "http", viewdataHost, viewdataPort, 80, "viewdata");

    digitalWrite(PIN_LED_RED, LED_ON);
    if (serverClient.connect(viewdataHost.c_str(), viewdataPort)) {
        LOGVD("Connection established");
        viewdataStatus = connectionStatus::CONNECTED;
        digitalWrite(PIN_LED_RED, LED_OFF);
        return true;
    } 

    LOGVD("Connection failed");
    digitalWrite(PIN_LED_RED, LED_OFF);
    return false;
    
}

void phoneOnHookViewdata()
{
    if (serverClient.connected()) {
        serverClient.stop();
    } 
}

void handleViewdata(uint8_t data)
{
    // Implementation for handling incoming viewdata data
    if (serverClient.connected())
    {
        // Write the byte directly to the server socket
        serverClient.write(data);
    } else {
        // Handle the case when the server is not connected
        LOGVD("No connection to Viewdata server");
        disconnectViewdata();
    }
}

void handleViewdataPageReload()
{
    handleViewdata('\x3A');
    handleViewdata('0');
    handleViewdata('0');
    handleViewdata('\x5F');
}

void pollViewdata()
{
    // Implementation for polling the viewdata connection
    switch (viewdataStatus) {

        case connectionStatus::IDLE:
            // No active connection
            break;
    
        case connectionStatus::CONNECTING:
#if defined(M2009EMULATOR)
            if (viewdataMdnsLookupPending) {
                if (!viewdataMdnsLookupResolved &&
                    static_cast<int32_t>(millis() - viewdataMdnsLookupDeadline) < 0) {
                    return;
                }
                if (!finishViewdataMdnsLookup()) {
                    LOGVD("DNS-SD failed for %s; refusing default port %d",
                          viewdataMdnsRequestedHost.c_str(), viewdataPort);
                    teletextInfoPage("Viewdata service not found",
                                     viewdataMdnsRequestedHost, "Check mDNS and service advertisement");
                    viewdataStatus = connectionStatus::DISCONNECTING;
                    return;
                }
            }
#else
            parseUrlWithMdnsService(fullUrl, "http", viewdataHost, viewdataPort, 80, "viewdata");
#endif
            if (millis() < viewdataConnectionTimer) {
                return; // Wait until the timer expires
            }
            digitalWrite(PIN_LED_RED, LED_ON);
            if (serverClient.connect(viewdataHost.c_str(), viewdataPort)) {
                LOGVD("Connection established");
                viewdataStatus = connectionStatus::CONNECTED;
            } else {
                LOGVD("Connection failed");
                char fullUrlCStr[40];
                snprintf(fullUrlCStr, sizeof(fullUrlCStr), "%s @ %d", viewdataHost.c_str(), viewdataPort);
            
                teletextInfoPage("Failed to connect", "Pas serverinstellingen aan", fullUrlCStr);
                viewdataStatus = connectionStatus::DISCONNECTING;
                viewdataConnectionTimer = millis() + 4000;
            }
            digitalWrite(PIN_LED_RED, LED_OFF);
            return; // Exit the function no polling until connection is made
    
        case connectionStatus::CONNECTED:
            // Connection established
            if (serverClient.connected()) {
                if (serverClient.available()) {
                    uint8_t internetByte = serverClient.read() & 0x7F;

                    // Intercept "\nNO CARRIER\n" OR "\rNO CARRIER\r" OR "\r\nNO CARRIER\r\n" sequences
                    static bool bLastCR = false;
                    
                    if (bLastCR || iGoodbyeStrIndex > 0) {
                        //LOGVD("%s [%c] (iGoodbyeStrIndex: %d)", GoodByStr.c_str(), GoodByStr[iGoodbyeStrIndex], iGoodbyeStrIndex);
                        if (internetByte == GoodByStr[iGoodbyeStrIndex] || iGoodbyeStrIndex == GoodByStr.length()) {
                            LOGVD("Matching NO CARRIER sequence");
                            iGoodbyeStrIndex++;
                            if (iGoodbyeStrIndex > GoodByStr.length() && (internetByte == '\r' || internetByte == '\n')) {
                                LOGVD("Detected NO CARRIER sequence");
                                // Last character of the "NO CARRIER" sequence is not send to keep to terminal online
                                handleSendByte('-');
                                handleSendByte('-');
                                disconnectViewdata();
                                return;
                            }
                        } else {
                            iGoodbyeStrIndex = 0;
                        }
                    }
                    bLastCR = (internetByte == '\r') || (internetByte == '\n');
                    handleSendByte(internetByte);
                }
            } else {
                // Handle the case when the server is not connected
                LOGVD("Lost connection to Viewdata server");
                disconnectViewdata();
            }
            break;

        case connectionStatus::DISCONNECTING:
            viewdataStatus = connectionStatus::IDLE;
            setConnectionType(connectionType::DISCONNECTED);
            break;
    }
}