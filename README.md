# Azure Logic Apps - Order Processing Microservices Architecture

##  Executive Summary

This project implements a complete **event-driven microservices architecture** using **Azure Logic Apps Standard** with **XSLT Data Mappers** and **Azure Service Bus pub/sub messaging**. The solution demonstrates enterprise-grade order processing with three decoupled workflows, real-time transformations, and external API integration.

##  Architecture Overview

### **High-Level Data Flow**
```
HTTP Request (OrderDetails)
        ↓
[Workflow A] Order Intake & Invoice Generation
        ↓ (Service Bus Topic: order-processing)
[Workflow B] Invoice Processing & Enrichment
        ↓ (Service Bus Topic: invoice-processing)
[Workflow C] Final Processing & API Integration
        ↓
External API Call + Response Logging
```

### **Technology Stack**
- **Platform**: Azure Logic Apps Standard (v4.844.100.25474)
- **Transformation Engine**: XSLT 3.0 Data Mappers with visual designer
- **Messaging**: Azure Service Bus Topics & Subscriptions (Pub/Sub)
- **Communication**: Asynchronous, event-driven architecture
- **Storage**: Azurite Storage Emulator (local development)
- **Development Environment**: VS Code with Azure Logic Apps Extension
- **Runtime**: .NET Framework worker with in-process execution
- **Service Bus Namespace**: sucafina-we-dev-sucalink-sb01.servicebus.windows.net

---

## Data Schemas

### **Schema 1: OrderDetails.json (Input)**
**Purpose**: Source schema for customer orders  
**Structure**:
```json
{
  "CustomerInfo": {
    "FirstName": "string",
    "LastName": "string", 
    "StreetAddress": "string",
    "City": "string",
    "State": "string",
    "ZipCode": "string"
  },
  "OrderItems": [
    {
      "ProductId": "string/integer",
      "Price": "integer", 
      "Quantity": "integer"
    }
  ]
}
```

### **Schema 2: CustomerInvoice.json (Intermediate)**
**Purpose**: Summarized invoice data from order processing  
**Structure**:
```json
{
  "customerName": "string",
  "Address": "string",
  "numberOfItems": "integer",
  "orderTotal": "integer"
}
```

### **Schema 3: ProcessedOrder.json (Output)**
**Purpose**: Final processed order with business summary  
**Structure**:
```json
{
  "invoiceSummary": "string",
  "processedTimestamp": "string (ISO 8601)"
}
```

---

## Data Mappers

### **Mapper 1: InvoiceSummary.xslt (OrderDetails → CustomerInvoice)**

**Transformation Logic**:
- **customerName**: `concat(CustomerInfo/FirstName, ' ', CustomerInfo/LastName)`
- **Address**: `concat(CustomerInfo/State, ' ,', CustomerInfo/City, ' ,', CustomerInfo/StreetAddress)`
- **numberOfItems**: `count(OrderItems)`
- **orderTotal**: `sum(OrderItems[Price * Quantity])`

**Generated XSLT**: Uses XSLT 3.0 with JSON processing functions

### **Mapper 2: ProcessedOrderMapper.xslt (CustomerInvoice → ProcessedOrder)**

**Transformation Logic**:
- **invoiceSummary**: `'Customer: ' + customerName + ', Items: ' + numberOfItems + ', Total: $' + orderTotal`
- **processedTimestamp**: `current-dateTime()` formatted as ISO 8601

**Generated XSLT**: Built using Data Mapper GUI with visual node connections

---

##  Workflow Specifications

### **Workflow A: Order Intake & Invoice Generation**

**File**: `azure-logicapp-test-datamapper-01/workflow.json`  
**Purpose**: Entry point for order processing, transforms orders to invoices

**Trigger**:
- **Type**: HTTP Request
- **Method**: POST
- **Schema**: OrderDetails.json
- **Endpoint**: `http://localhost:7071/api/azure-logicapp-test-datamapper-01/triggers/When_an_HTTP_request_is_received/invoke`

**Actions**:

1. **Transform_using_Data_Mapper_XSLT**
   - **Type**: XSLT Transform (Data Mapper)
   - **Input**: `@triggerBody()`
   - **Mapper**: `InvoiceSummary.xslt`
   - **Output**: CustomerInvoice JSON

2. **Publish_to_ServiceBus_Topic**
   - **Type**: Service Provider (Service Bus)
   - **Operation**: sendMessage
   - **Topic**: `order-processing`
   - **Content**: `@{string(body('Transform_using_Data_Mapper_XSLT'))}`
   - **Message ID**: `@{guid()}`
   - **Content Type**: application/json

3. **Response**
   - **Status**: 202 Accepted
   - **Body**: 
     ```json
     {
       "status": "accepted",
       "message": "Order received and published to processing pipeline",
       "timestamp": "2025-12-09T10:00:00Z"
     }
     ```

### **Workflow B: Invoice Processing & Enrichment**

**File**: `workflow-b-processor/workflow.json`  
**Purpose**: Processes invoices and creates enriched processed orders

**File**: `workflow-b-processor/workflow.json`  
**Purpose**: Middleware processor for invoice transformation

**Trigger**:
- **Type**: Service Bus Topic Subscription
- **Operation**: receiveTopicMessages
- **Topic**: `order-processing`
- **Subscription**: `invoice-processor-sub`
- **Auto-triggered**: When messages arrive from Workflow A

**Actions**:

1. **Transform_CustomerInvoice_to_ProcessedOrder**
   - **Type**: XSLT Transform (Data Mapper)
   - **Input**: `@base64ToString(triggerBody()?[0]?['contentData'])`
   - **Mapper**: `ProcessedOrderMapper.xslt`
   - **Output**: ProcessedOrder JSON with timestamp

2. **Publish_to_Invoice_Processing_Topic**
   - **Type**: Service Provider (Service Bus)
   - **Operation**: sendMessage
   - **Topic**: `invoice-processing`
   - **Content**: `@{string(body('Transform_CustomerInvoice_to_ProcessedOrder'))}`
   - **Message ID**: `@{guid()}`

### **Workflow C: Final Processing & API Integration**

**File**: `workflow-c-final/workflow.json`  
**Purpose**: Final processing stage with external API integration

**Trigger**:
- **Type**: Service Bus Topic Subscription
- **Operation**: receiveTopicMessages
- **Topic**: `invoice-processing`
- **Subscription**: `invoice-processing-sub`
- **Auto-triggered**: When messages arrive from Workflow B

**Actions**:

1. **Parse_Processed_Order**
   - **Type**: Parse JSON
   - **Input**: `@base64ToString(triggerBody()?[0]?['contentData'])`
   - **Schema**: ProcessedOrder.json

2. **Call_External_API**
   - **Type**: HTTP GET
   - **URL**: `https://tech-hub-eleaning.onrender.com/api/v1/courses`
   - **Headers**: Content-Type: application/json
   - **Purpose**: Fetch courses data for order enrichment

3. **Log_API_Response**
   - **Type**: Compose
   - **Output**: Logs API response details
   - **Data**: Response body and status code

---

##  Service Bus Configuration

### **Azure Service Bus Namespace**
- **Name**: `sucafina-we-dev-sucalink-sb01`
- **Region**: West Europe
- **Pricing Tier**: Standard (supports topics)

### **Topics & Subscriptions**

#### **Topic 1: order-processing**
- **Purpose**: Carries CustomerInvoice messages from Workflow A to Workflow B
- **Subscription**: `invoice-processor-sub`
  - **Max Delivery Count**: 10
  - **Lock Duration**: 30 seconds
  - **Enable Dead Lettering**: Yes

#### **Topic 2: invoice-processing**
- **Purpose**: Carries ProcessedOrder messages from Workflow B to Workflow C
- **Subscription**: `invoice-processing-sub`
  - **Max Delivery Count**: 10
  - **Lock Duration**: 30 seconds
  - **Enable Dead Lettering**: Yes

### **Connection Configuration**

**File**: `connections.json`
```json
{
  "serviceProviderConnections": {
    "serviceBusConnection": {
      "parameterValues": {
        "connectionString": "@appsetting('ServiceBus_ConnectionString')"
      },
      "serviceProvider": {
        "id": "/serviceProviders/serviceBus"
      }
    }
  }
}
```

**File**: `local.settings.json` 
```json
{
  "Values": {
    "ServiceBus_ConnectionString": "Endpoint=sb://xxxxxx-we-dev-xxxxx-sb01.servicebus.windows.net/;SharedAccessKeyName=...;SharedAccessKey=...",
    "OrderProcessing_Topic": "order-processing",
    "OrderProcessing_Subscription": "invoice-processor-sub",
    "InvoiceProcessing_Topic": "invoice-processing",
    "InvoiceProcessing_Subscription": "invoice-processing-sub"
  }
}
```

---

## 🧪 Testing Guide

### **Test Payload Example**

```json
{
  "CustomerInfo": {
    "FirstName": "Yves",
    "LastName": "IRADUKUNDA",
    "StreetAddress": "123 Main St",
    "City": "Nyamirambo",
    "State": "Kigali",
    "ZipCode": "62701"
  },
  "OrderItems": [
    {
      "ProductId": 1,
      "Price": 20,
      "Quantity": 5
    },
    {
      "ProductId": 2,
      "Price": 56,
      "Quantity": 3
    },
    {
      "ProductId": 3,
      "Price": 100,
      "Quantity": 30
    }
  ]
}
```

### **Using PowerShell**

```powershell
$testOrder = @{
    CustomerInfo = @{
        FirstName = "Yves"
        LastName = "IRADUKUNDA"
        StreetAddress = "123 Main St"
        City = "Nyamirambo"
        State = "Kigali"
        ZipCode = "62701"
    }
    OrderItems = @(
        @{ ProductId = 1; Price = 20; Quantity = 5 },
        @{ ProductId = 2; Price = 56; Quantity = 3 },
        @{ ProductId = 3; Price = 100; Quantity = 30 }
    )
} | ConvertTo-Json -Depth 10

Invoke-RestMethod -Uri "http://localhost:7071/api/azure-logicapp-test-datamapper-01/triggers/When_an_HTTP_request_is_received/invoke" `
    -Method POST `
    -Body $testOrder `
    -ContentType "application/json"
```

### **Using Postman**

1. **Method**: POST
2. **URL**: `http://localhost:7071/api/azure-logicapp-test-datamapper-01/triggers/When_an_HTTP_request_is_received/invoke`
3. **Headers**: `Content-Type: application/json`
4. **Body**: Raw JSON (see test payload above)

### **Expected Workflow A Response**

```json
{
  "status": "accepted",
  "message": "Order received and published to processing pipeline",
  "timestamp": "2025-12-09T10:00:00Z"
}
```

### **Monitoring Workflow Execution**

1. **View Run History**:
   - Open Logic Apps Designer in VS Code
   - Click on each workflow to see execution history
   - Inspect inputs/outputs of each action

2. **Service Bus Explorer**:
   - Connect to Service Bus namespace
   - View message counts in topics/subscriptions
   - Inspect dead-letter queues for failures

---

##  Local Development Setup

### **Prerequisites**

- Visual Studio Code
- Azure Logic Apps Extension
- Azure Functions Core Tools v4.x
- .NET SDK
- Azurite Storage Emulator
- Azure Service Bus namespace (or use Azure Service Bus Emulator)

### **Installation Steps**

1. **Clone Repository**
   ```bash
   git clone https://github.com/iraduyves/azure-logic-app.git
   cd azure-logicapp-test-data-mappers-01
   ```

2. **Configure Local Settings**
   - Copy `local.settings.json.example` to `local.settings.json`
   - Add your Service Bus connection string
   - Configure topic/subscription names

3. **Start Azurite**
   ```bash
   azurite --silent --location ./__azurite__ --debug ./__azurite__/debug.log
   ```

4. **Start Logic Apps**
   ```bash
   func start
   ```

5. **Verify Workflows**
   - Check console output for registered functions
   - Ensure all 3 workflows appear in function list

---

##  Project Structure

```
azure-logicapp-test-data-mappers-01/
├── .git/                                 # Git repository
├── .gitignore                            # Git ignore rules
├── .funcignore                           # Azure Functions ignore rules
├── host.json                             # Functions host configuration
├── local.settings.json                   # Local environment variables (not committed)
├── connections.json                      # Service Bus connections (not committed)
├── AzuriteConfig                         # Azurite configuration
├── README.md                             # This file
│
├── Artifacts/
│   ├── DataMapper/
│   │   ├── Extensions/
│   │   ├── Functions/
│   │   └── InlineXslt/
│   ├── Maps/
│   │   ├── InvoiceSummary.xslt         # OrderDetails → CustomerInvoice
│   │   └── ProcessedOrderMapper.xslt   # CustomerInvoice → ProcessedOrder
│   ├── MapDefinitions/
│   │   ├── InvoiceSummary.lml          # Visual mapper definition
│   │   └── ProcessedOrderMapper.lml    # Visual mapper definition
│   ├── Rules/
│   └── Schemas/
│       ├── OrderDetails.json            # Input schema
│       ├── CustomerInvoice.json         # Intermediate schema
│       └── ProcessedOrder.json          # Output schema
│
├── azure-logicapp-test-datamapper-01/
│   └── workflow.json                    # Workflow A definition
│
├── workflow-b-processor/
│   └── workflow.json                    # Workflow B definition
│
├── workflow-c-final/
│   └── workflow.json                    # Workflow C definition
│
├── workflow-designtime/                 # Design-time artifacts (not committed)
│
└── lib/
    └── builtinOperationSdks/            # SDK dependencies (not committed)
```

---

##  Troubleshooting

### **Common Issues**

1. **"No job functions found" Error**
   - **Cause**: Invalid Service Bus operation IDs or configuration
   - **Solution**: Verify `connections.json` and operation IDs in workflows
   - **Check**: Ensure Service Bus connection string is valid

2. **404 Errors on Workflow Endpoints**
   - **Cause**: Workflows not registered due to validation errors
   - **Solution**: Check func console for workflow validation errors
   - **Fix**: Correct any schema or operation configuration issues

3. **Service Bus Messages Not Processing**
   - **Cause**: Subscription not receiving messages or lock timeout
   - **Solution**: Check Service Bus Explorer for message status
   - **Verify**: Dead-letter queues for failed messages

4. **Base64 Content Errors**
   - **Cause**: Incorrect content data access in Service Bus triggers
   - **Solution**: Use `@base64ToString(triggerBody()?[0]?['contentData'])`
   - **Note**: Service Bus returns array of messages

---

##  Key Learnings

### **Architecture Patterns**

1. **Event-Driven Microservices**: Decoupled workflows communicate via Service Bus pub/sub
2. **Message Transformation**: XSLT Data Mappers provide visual, maintainable transformations
3. **Asynchronous Processing**: HTTP 202 Accepted with background processing
4. **Reliable Messaging**: Service Bus ensures at-least-once delivery with dead-lettering

### **Best Practices**

1. **Always use `string()` conversion** when publishing to Service Bus topics
2. **Include `messageId`** for message deduplication and tracking
3. **Use base64ToString()** to decode Service Bus message content
4. **Access first array element** `[0]` when reading Service Bus trigger body
5. **Configure dead-letter queues** for failed message handling
6. **Use correlation IDs** for end-to-end tracing across workflows

### **Service Bus Integration**

- Service Bus triggers are auto-invoked (no manual HTTP calls)
- Messages are base64-encoded in Service Bus
- Topics support multiple subscribers (pub/sub pattern)
- Subscriptions can have filters and rules
- Maximum message size: 256 KB (Standard tier)

---

##  Support & Contact

For questions or issues with this implementation:
- **Project**: Azure Logic Apps Order Processing
- **Developer**: Yves Iradukunda
- **Email**: iradukundayves11@gmail.com

---

## Conclusion

This implementation demonstrates a production-ready **microservices architecture** using **Azure Logic Apps Standard** with **Data Mappers**. The solution provides complete **business process automation** with **visual transformation design**, **enterprise scalability**, and **comprehensive monitoring capabilities**.

The architecture successfully transforms complex **order data** through **multiple business stages** while maintaining **data integrity**, **audit trails**, and **performance optimization** suitable for **enterprise-scale deployments**.

