# Backend Integration Tests - Merma Breakdown Feature

## IT-1: Quickfilter State Retrieval
```
Given a user is in Merma detail view
When the user accesses the view
Then the backend API returns the current quickfilter state (section and product selections)
And the state includes all available sections and products
```

## IT-2: Breakdown Data Aggregation by Section
```
Given a user has selected one or more sections in quickfilters
When the backend processes the request for Merma breakdown
Then the API returns Merma data aggregated by section
And the response includes Merma percentage for each section
And the response includes campaign goal data if configured
```

## IT-3: Breakdown Data Aggregation by Product
```
Given a user has selected exactly one section in quickfilters
When the backend processes the request for Merma breakdown
Then the API returns Merma data aggregated by product within the selected section
And the response includes Merma percentage for each product
```

## IT-4: Goal Dot and Red Line Data Generation
```
Given a user accesses Merma detail view with a configured campaign goal
When the backend processes the request for Merma breakdown
Then the API returns goal dot data for each section
And the API returns red line data for sections exceeding the goal percentage
```

## IT-5: Error Handling for Invalid Quickfilter State
```
Given a user sends an invalid quickfilter state (e.g., malformed data or non-existent IDs)
When the backend processes the request
Then the API returns an error response (4xx)
And the error message indicates the validation failure
And no breakdown data is returned
```