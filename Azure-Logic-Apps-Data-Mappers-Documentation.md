# Azure Logic Apps Data Mappers & 3-Workflow Architecture

## Executive Summary

This document outlines a comprehensive **3-workflow microservices architecture** implemented using **Azure Logic Apps Standard** with **Data Mappers** for JSON-to-JSON transformations. The solution demonstrates enterprise-grade order processing with multiple transformation stages, asynchronous communication patterns, and complete end-to-end visibility.

---

## Architecture Overview

### **High-Level Data Flow**
```
External Request (OrderDetails)
        ↓
[Workflow A] → Transform → HTTP Call
        ↓
[Workflow B] → Transform → HTTP Call  
        ↓
[Workflow C] → Final Response
```

### **Technology Stack**
- **Platform**: Azure Logic Apps Standard (Local Development)
- **Transformation Engine**: XSLT 3.0 Data Mappers
- **Communication**: HTTP-based workflow orchestration
- **Development Environment**: VS Code with Azure Logic Apps Extension
- **Runtime**: Azure Functions Core Tools v4.x with .NET worker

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

## Workflow Specifications

### **Workflow A: Order Intake & Initial Processing**

**File**: `azure-logicapp-test-datamapper-01/workflow.json`

**Trigger**:
- **Type**: HTTP Request
- **Method**: POST
- **Schema Validation**: OrderDetails.json
- **Endpoint**: `http://localhost:7071/api/azure-logicapp-test-datamapper-01/triggers/When_an_HTTP_request_is_received/invoke`

**Actions**:
1. **Transform_using_Data_Mapper_XSLT**
   - **Input**: `@triggerBody()`
   - **Mapper**: InvoiceSummary.xslt
   - **Output**: CustomerInvoice JSON

2. **Send_message_to_queue** 
   - **Type**: HTTP POST
   - **Target**: Workflow B
   - **Payload**: CustomerInvoice data
   - **URL**: `http://localhost:7071/api/workflow-b-processor/triggers/manual/invoke`

3. **Response**
   - **Status**: 200 OK
   - **Body**: Complete processing results (see Expected Response)

**Expected Response**:
```json
{
  "originalOrder": { /* Original OrderDetails input */ },
  "customerInvoice": {
    "customerName": "Yves IRADUKUNDA",
    "Address": "Kigali ,Nyamirambo ,123 Main St", 
    "numberOfItems": 3,
    "orderTotal": 3268
  },
  "finalResult": { /* Complete B→C chain results */ },
  "message": "Complete order processing finished",
  "timestamp": "2025-12-05T13:50:54.3629414Z"
}
```

### **Workflow B: Secondary Processing & Orchestration**

**File**: `workflow-b-processor/workflow.json`

**Trigger**:
- **Type**: HTTP Request (Manual)
- **Schema Validation**: CustomerInvoice.json
- **Called By**: Workflow A

**Actions**:
1. **Transform_CustomerInvoice_to_ProcessedOrder**
   - **Input**: `@triggerBody()` (CustomerInvoice)
   - **Mapper**: ProcessedOrderMapper.xslt
   - **Output**: ProcessedOrder JSON

2. **Call_Workflow_C**
   - **Type**: HTTP POST
   - **Target**: Workflow C
   - **Payload**: ProcessedOrder data
   - **URL**: `http://localhost:7071/api/workflow-c-final/triggers/manual/invoke`

3. **Response**
   - **Status**: 200 OK
   - **Body**: Aggregated B+C results

**Expected Response**:
```json
{
  "workflowB": {
    "inputReceived": { /* CustomerInvoice from A */ },
    "transformedOutput": {
      "invoiceSummary": "Customer: Yves IRADUKUNDA, Items: 3, Total: $3268",
      "processedTimestamp": "2025-12-05T13:50:54Z"
    }
  },
  "workflowC": { /* Results from Workflow C */ },
  "message": "Complete processing chain finished",
  "allWorkflows": "A→B→C completed successfully"
}
```

### **Workflow C: Final Processing & Response**

**File**: `workflow-c-final/workflow.json`

**Trigger**:
- **Type**: HTTP Request (Manual)
- **Schema Validation**: ProcessedOrder.json
- **Called By**: Workflow B

**Actions**:
1. **Final_Response**
   - **Type**: HTTP Response
   - **Status**: 200 OK
   - **Body**: Enhanced ProcessedOrder with metadata

**Expected Response**:
```json
{
  "processedOrder": {
    "invoiceSummary": "Customer: Yves IRADUKUNDA, Items: 3, Total: $3268",
    "processedTimestamp": "2025-12-05T13:50:54Z"
  },
  "completedAt": "2025-12-05T13:50:54.1559772Z",
  "workflow": "C - Final Processing", 
  "status": "completed"
}
```

---

## Complete End-to-End Response

### **Final Aggregated Response from Workflow A**:

```json
{
  "originalOrder": {
    "CustomerInfo": {
      "FirstName": "Yves",
      "LastName": "IRADUKUNDA", 
      "StreetAddress": "123 Main St",
      "City": "Nyamirambo",
      "State": "Kigali",
      "ZipCode": "62701"
    },
    "OrderItems": [
      { "ProductId": 1, "Price": 20, "Quantity": 5 },
      { "ProductId": 2, "Price": 56, "Quantity": 3 },
      { "ProductId": 3, "Price": 100, "Quantity": 30 }
    ]
  },
  "customerInvoice": {
    "customerName": "Yves IRADUKUNDA",
    "Address": "Kigali ,Nyamirambo ,123 Main St",
    "numberOfItems": 3,
    "orderTotal": 3268
  },
  "finalResult": {
    "workflowB": {
      "inputReceived": {
        "customerName": "Yves IRADUKUNDA", 
        "Address": "Kigali ,Nyamirambo ,123 Main St",
        "numberOfItems": 3,
        "orderTotal": 3268
      },
      "transformedOutput": {
        "invoiceSummary": "Customer: Yves IRADUKUNDA, Items: 3, Total: $3268",
        "processedTimestamp": "2025-12-05T13:50:54Z" 
      }
    },
    "workflowC": {
      "processedOrder": {
        "invoiceSummary": "Customer: Yves IRADUKUNDA, Items: 3, Total: $3268",
        "processedTimestamp": "2025-12-05T13:50:54Z"
      },
      "completedAt": "2025-12-05T13:50:54.1559772Z",
      "workflow": "C - Final Processing",
      "status": "completed"
    },
    "message": "Complete processing chain finished", 
    "allWorkflows": "A→B→C completed successfully"
  },
  "message": "Complete order processing finished",
  "timestamp": "2025-12-05T13:50:54.3629414Z"
}
```

---

## Business Value & Benefits

### **Architectural Benefits**
- **Separation of Concerns**: Each workflow has single responsibility
- **Scalability**: Individual workflows can be scaled independently
- **Maintainability**: Easy to modify individual transformation logic
- **Testability**: Each component can be tested in isolation
- **Visibility**: Complete end-to-end traceability

### **Data Mapper Benefits**
- **Visual Development**: GUI-based transformation design
- **Code Generation**: Automatic XSLT generation from visual mappings
- **Type Safety**: Schema-based validation and IntelliSense
- **Performance**: Compiled XSLT 3.0 transformations
- **Reusability**: Mappers can be shared across workflows

### **Development Benefits**
- **Local Development**: Full localhost testing capability
- **Debugging**: Step-by-step workflow execution visibility
- **Version Control**: All artifacts stored as JSON/XSLT files
- **CI/CD Ready**: Deployable to Azure Logic Apps Standard

---

## Testing & Validation

### **Sample Test Request**:
```bash
POST http://localhost:7071/api/azure-logicapp-test-datamapper-01/triggers/When_an_HTTP_request_is_received/invoke
Content-Type: application/json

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
    { "ProductId": 1, "Price": 20, "Quantity": 5 },
    { "ProductId": 2, "Price": 56, "Quantity": 3 },
    { "ProductId": 3, "Price": 100, "Quantity": 30 }
  ]
}
```

### **Success Indicators**:
- ✅ **Response Status**: 200 OK
- ✅ **Complete Data Flow**: A→B→C chain execution
- ✅ **Data Transformations**: All mappings applied correctly
- ✅ **Timestamp Generation**: Real-time processing timestamps
- ✅ **Schema Validation**: Input validation at each stage

---

## Conclusion

This implementation demonstrates a production-ready **microservices architecture** using **Azure Logic Apps Standard** with **Data Mappers**. The solution provides complete **business process automation** with **visual transformation design**, **enterprise scalability**, and **comprehensive monitoring capabilities**.

The architecture successfully transforms complex **order data** through **multiple business stages** while maintaining **data integrity**, **audit trails**, and **performance optimization** suitable for **enterprise-scale deployments**.

---

*Document generated: December 5, 2025*  
*Architecture Status: ✅ Fully Functional*  
*Test Results: ✅ All Workflows Passing*