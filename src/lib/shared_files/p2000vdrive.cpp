#if defined(M2009EMULATOR)  // Only include this code for the M2009 emulator
#define ENABLE_LOG_VDRV 1
#include "config.h"

#include "wifi-portal.h"
#include "network.h"
#include "viewdata.h"
#include "p2000vdrive.h"
#include "vdrive_images.h"

static size_t vdriveBootSent = 0;
static bool vdriveBootTransferActive = false;

WiFiClient vdriveClient;

std::string vdriveHost = "";
int vdrivePort = DEFAULT_VDRIVE_PORT;
connectionStatus vdriveStatus = connectionStatus::IDLE;

static bool isValidVdriveUrl(const std::string& url)
{
    return !url.empty() && url.find_first_not_of(" \t\r\n") != std::string::npos;
}

bool openVdriveSocketConnection()
{
    LOGVDRV("Opening Vdrive connection to %s:%d", vdriveHost.c_str(), vdrivePort);
    digitalWrite(PIN_LED_RED, LED_ON);

    if (vdriveClient.connected()) {
        vdriveClient.stop();
    }

    if (!vdriveClient.connect(vdriveHost.c_str(), vdrivePort)) {
        LOGVDRV("Vdrive connection failed");
        digitalWrite(PIN_LED_RED, LED_OFF);
        vdriveStatus = connectionStatus::IDLE;
        return false;
    }

    vdriveStatus = connectionStatus::CONNECTED;
    digitalWrite(PIN_LED_RED, LED_OFF);
    LOGVDRV("Vdrive connection established");
    return true;
}

bool openVdriveConnection(std::string url)
{
    if (!isValidVdriveUrl(url)) {
        LOGVDRV("Invalid Vdrive server URL");
        return false;
    }

    parseUrlWithMdnsService(url, "p2000vdrive", vdriveHost, vdrivePort, DEFAULT_VDRIVE_PORT);
    LOGVDRV("Opening Vdrive connection to %s:%d", vdriveHost.c_str(), vdrivePort);
    return openVdriveSocketConnection();
}

bool openVdriveConnection()
{
    if (vdriveHost == "") { 
        LOGFTP("Select first Vdrive server in phonebook");
        for (int i = 0; i < MAX_PHONEBOOK_ITEMS; ++i) {
            if (phonebook[i].url != nullptr && phonebook[i].url[0] != '\0' && phonebook[i].name != nullptr && phonebook[i].name[0] != '\0'
                && phonebook[i].type == ServerType::P2000VDRIVE) {
                LOGFTP("Select server %d: %s", i, phonebook[i].name);
                parseUrlWithMdnsService(phonebook[i].url, "p2000vdrive", vdriveHost, vdrivePort, DEFAULT_VDRIVE_PORT);
                if (vdriveHost != "") {          
                    break; // Stop searching once a valid Vdrive server is found
                }
            }
        }
    }

    if (vdriveHost != "") {
        return openVdriveSocketConnection();
    }   
    return false;
}

void disconnectVdrive()
{
    LOGVDRV("Disconnecting Vdrive");
    if (vdriveClient.connected()) {
        vdriveClient.stop();
    }
    vdriveStatus = connectionStatus::IDLE;
    digitalWrite(PIN_LED_RED, LED_OFF);
    disconnect();
}

void handleVdrive(uint8_t data)
{
    if (!vdriveClient.connected()) {
        LOGVDRV("No connection to Vdrive server");
        disconnectVdrive();
        return;
    }

    vdriveClient.write(data);
}

void pollVdrive()
{
    if (vdriveBootTransferActive) {
        while (vdriveBootSent < VDRIVE_JWS_TRK0_DOS_BIN_SIZE && !isRxQueueFull()) {
            handleSendByteAlways(VDRIVE_JWS_TRK0_DOS_BIN[vdriveBootSent++]);
        }

        while (vdriveBootSent >= VDRIVE_JWS_TRK1_LOADER_BIN_SIZE &&
               vdriveBootSent < VDRIVE_JWS_TRK0_DOS_BIN_SIZE + VDRIVE_JWS_TRK1_LOADER_BIN_SIZE &&
               !isRxQueueFull()) {
            const size_t upperOffset = vdriveBootSent - VDRIVE_JWS_TRK0_DOS_BIN_SIZE;
            handleSendByteAlways(VDRIVE_JWS_TRK1_LOADER_BIN[upperOffset]);
            vdriveBootSent++;
        }

        if (vdriveBootSent >= VDRIVE_JWS_TRK1_LOADER_BIN_SIZE + VDRIVE_JWS_TRK1_LOADER_BIN_SIZE) {
            if (isRxQueueEmpty()) {  
                LOGVDRV("Vdrive boot transfer completed");
                vdriveBootTransferActive = false;
                vdriveStatus = connectionStatus::DISCONNECTING;
            }
        }
    }

    switch (vdriveStatus) {
        case connectionStatus::IDLE:
        case connectionStatus::CONNECTING:
            break;

        case connectionStatus::CONNECTED:
            if (!vdriveClient.connected()) {
                if (isRxQueueEmpty()) {
                    LOGVDRV("Lost connection to P2000 Vdrive server");
                    vdriveStatus = connectionStatus::DISCONNECTING;
                }
                digitalWrite(PIN_LED_RED, LED_OFF);
                break;
            }
            digitalWrite(PIN_LED_RED, LED_ON);
            while (vdriveClient.available() && !isRxQueueFull()) {
                handleSendByteAlways(static_cast<uint8_t>(vdriveClient.read()));
            }
            break;

        case connectionStatus::DISCONNECTING:
            disconnectVdrive();
            vdriveStatus = connectionStatus::IDLE;
            setConnectionType(connectionType::DISCONNECTED);
            break;
    }
}

void phoneOnHookVdrive()
{
    LOGVDRV("Phone on hook: disconnecting Vdrive");
    if (vdriveClient.connected()) {
        vdriveClient.stop();
    }
    vdriveBootTransferActive = false;
    vdriveStatus = connectionStatus::IDLE;
    digitalWrite(PIN_LED_RED, LED_OFF);
}

void startVdriveBootTransfer()
{
    vdriveBootSent = 0;
    vdriveBootTransferActive = true;
    m_activeDialoutConnection = true;
    digitalWrite(PIN_LED_RED, LED_ON);
}
#endif  // M2009EMULATOR