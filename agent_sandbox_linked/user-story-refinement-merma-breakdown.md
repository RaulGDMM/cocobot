# User Story Refinement: ONE Store - Merma Breakdown by Section/Product

## 1. User Story Refinement

**Original Story:**
> AS a ONE Store user analysing Merma
> I WANT a breakdown by section/product
> SO THAT I can analyse thoughtfully my store Merma by each section/product

**Refined Story:**
> AS a ONE Store user analysing Merma
> I WANT to view a breakdown of Merma by section and/or product
> SO THAT I can analyse Merma thoughtfully by section and/or product to identify improvement opportunities

**Business Value:**
- Provides visibility into Merma distribution across sections and products
- Enables data-driven decision making for inventory and process optimization
- Supports operational efficiency by highlighting high-impact areas

**Acceptance Criteria (Refined):**

1. **AC-1:** Merma breakdown by section is displayed by default
   - Given a user is in the Operations module
   - When the user accesses Merma detail view
   - And no section or product quickfilter is selected (default state)
   - Then the "Breakdown by section" section is displayed between Summary and Origin sections

2. **AC-2:** Merma breakdown by section is shown when multiple sections are selected
   - Given a user is in Merma detail view
   - When zero or multiple sections are selected (Section quickfilter is empty or has >1 value)
   - Then the "Breakdown by section" is displayed
   - And a graph is shown for each selected section displaying the store Merma percentage in dark color
   - And the Merma campaign goal is represented by a dot on each graph
   - And a red line indicates exceeded Merma values
   - And the display follows the specified design

3. **AC-3 (Clarified):** No breakdown is displayed when section and product are selected together
   - Given a user is in Merma detail view
   - When both a section and a product are selected in the quickfilters
   - Then no breakdown section is displayed

4. **AC-4:** Merma breakdown by product is displayed when a single section is selected
   - Given a user is in Merma detail view
   - When exactly one section is selected (Section quickfilter is not empty)
   - Or when the store has only one section
   - Then the "Breakdown by product" is displayed
   - And follows the same design as the breakdown by section (Scenario 2)
   - And the display follows the specified design

5. **AC-5:** No breakdown is displayed when only product is selected
   - Given a user is in Merma detail view
   - When a product is selected without a corresponding section selection
   - Then no breakdown section is displayed

---

## 2. Analysis and Edge Cases

**INVEST (INVEST) Assessment:**

- **Independent:** Yes, this feature is self-contained
- **Negotiable:** Yes, the exact design and metrics can be discussed
- **Valuable:** Yes, provides critical visibility into Merma distribution
- **Estimable:** Yes, complexity can be estimated based on requirements
- **Small:** Medium complexity (requires UI, data aggregation, and graph rendering)
- **Testable:** Yes, all acceptance criteria can be tested

**Edge Cases Identified:**

1. Empty store with no sections
2. Store with exactly one section (both AC-2 and AC-4 conditions apply)
3. Store with multiple sections, user selects all sections
4. User selects no sections (default state)
5. User selects section but no products
6. Product-only selection without section
7. Campaign goal not set (no objective)
8. All sections exceed the Merma goal (all red lines)
9. Mixed sections within and outside goal
10. Performance with large datasets (many sections/products)
11. User navigates between sections/products without reloading
12. Quickfilter state is preserved across navigation

**Additional Acceptance Criteria (Gherkin):**

6. **AC-6:** Campaign goal is displayed when defined
   - Given a user is in Merma detail view
   - When a Merma campaign goal is configured
   - Then the goal value is displayed in the breakdown view
   - And the goal dot appears on the graph(s)

7. **AC-7:** No goal is displayed when not configured
   - Given a user is in Merma detail view
   - When no Merma campaign goal is configured
   - Then the goal dot does not appear on the graph(s)

8. **AC-8:** Breakdown updates when quickfilters change
   - Given a user is in Merma detail view with breakdown displayed
   - When the user modifies section or product quickfilters
   - Then the breakdown view updates accordingly
   - And the update happens in real-time or within 2 seconds

---

## 3. Test Strategy

**Recommended Test Types:**

1. **Unit Tests:**
   - Breakdown calculation logic for section and product
   - Merma percentage calculation
   - Campaign goal validation
   - Exceeded Merma detection

2. **Integration Tests:**
   - Quickfilter state management
   - Data fetching from backend API
   - Graph rendering with correct data
   - Breakdown display logic based on filter combinations

3. **System Tests (UI):**
   - User flows for accessing Merma detail view
   - Breakdown section display in different scenarios
   - Graph rendering and visual correctness
   - Responsive design across devices

4. **Performance Tests:**
   - Load time with large datasets
   - Real-time update responsiveness
   - Memory usage with many sections

5. **Acceptance Tests:**
   - All acceptance criteria scenarios
   - User workflows for different filter combinations

**Test Coverage Goals:**
- All AC scenarios covered
- All edge cases covered
- Both positive and negative test cases
- UI/UX validation

---

## 4. Functional Test Scenarios

### AC-1: Breakdown by section by default

**TC-1.1:** Display breakdown by section on initial access
```
Given a user is in the Operations module
When the user accesses Merma detail view
And the section and product quickfilters are empty (default state)
Then the "Breakdown by section" section is displayed
And it appears between Summary and Origin sections
```

**TC-1.2:** Verify default section breakdown content
```
Given a user is in the Operations module
When the user accesses Merma detail view with empty quickfilters
Then the breakdown by section is displayed
And a graph is shown for the store's sections
And the Merma percentage is shown in dark color
```

---

### AC-2: Breakdown by section for multiple selections

**TC-2.1:** Display breakdown by section when multiple sections are selected
```
Given a user is in Merma detail view
When the user selects two or more sections in the quickfilters
Then the "Breakdown by section" is displayed
And a graph is shown for each selected section
And the Merma percentage is shown in dark color
```

**TC-2.2:** Verify goal dot on graph for multiple sections
```
Given a user is in Merma detail view
When the user selects multiple sections
And a Merma campaign goal is configured
Then a goal dot appears on each graph
```

**TC-2.3:** Verify red line for exceeded Merma in multiple sections
```
Given a user is in Merma detail view
When the user selects multiple sections
And one or more sections exceed the Merma goal percentage
Then a red line is displayed on those sections' graphs
```

**TC-2.4:** Verify design compliance for multiple sections
```
Given a user is in Merma detail view
When multiple sections are selected
Then the breakdown display follows the specified design
```

---

### AC-3: No breakdown when both section and product are selected

**TC-3.1:** Hide breakdown when section and product both selected
```
Given a user is in Merma detail view
When the user selects both a section and a product in the quickfilters
Then no breakdown section is displayed
```

**TC-3.2:** Verify other sections still work when section+product selected
```
Given a user is in Merma detail view
When the user selects both a section and a product in the quickfilters
And the user clears the product selection but keeps the section
Then the breakdown by section is displayed
```

---

### AC-4: Breakdown by product for single section

**TC-4.1:** Display breakdown by product when single section is selected
```
Given a user is in Merma detail view
When the user selects exactly one section in the quickfilters
And the store has multiple sections
Then the "Breakdown by product" is displayed
```

**TC-4.2:** Display breakdown by product when store has only one section
```
Given a user is in Merma detail view
When the store has only one section
And no section is explicitly selected
Then the "Breakdown by product" is displayed
```

**TC-4.3:** Verify product breakdown follows section design
```
Given a user is in Merma detail view
When the user selects one section
Then the breakdown by product follows the same design as breakdown by section
```

**TC-4.4:** Verify design compliance for product breakdown
```
Given a user is in Merma detail view
When one section is selected
Then the breakdown display follows the specified design
```

---

### AC-5: No breakdown when only product is selected

**TC-5.1:** Hide breakdown when product is selected alone
```
Given a user is in Merma detail view
When the user selects a product in the quickfilters
And no section is selected
Then no breakdown section is displayed
```

---

### AC-6: Campaign goal is displayed when defined

**TC-6.1:** Display goal dot on graph when goal is configured
```
Given a user is in Merma detail view
When a Merma campaign goal is configured
And the breakdown is displayed
Then a goal dot appears on the relevant graph(s)
```

**TC-6.2:** Display goal percentage when goal is configured
```
Given a user is in Merma detail view
When a Merma campaign goal is configured
And the breakdown is displayed
Then the goal percentage value is displayed
```

---

### AC-7: No goal is displayed when not configured

**TC-7.1:** No goal dot when goal is not configured
```
Given a user is in Merma detail view
When no Merma campaign goal is configured
And the breakdown is displayed
Then no goal dot appears on the graph(s)
```

---

### AC-8: Breakdown updates when quickfilters change

**TC-8.1:** Update breakdown when section filter changes
```
Given a user is in Merma detail view with breakdown displayed
When the user changes the section selection in the quickfilters
Then the breakdown updates accordingly
```

**TC-8.2:** Update breakdown when product filter changes
```
Given a user is in Merma detail view with breakdown displayed
When the user changes the product selection in the quickfilters
Then the breakdown updates accordingly
```

**TC-8.3:** Verify real-time or near-real-time updates
```
Given a user is in Merma detail view with breakdown displayed
When the user modifies a quickfilter
Then the breakdown view updates within 2 seconds
```

---

### Negative Test Cases

**TC-NEG-1:** Empty store with no sections
```
Given a store with no sections
And a user in Merma detail view
When the user accesses the view
Then no breakdown is displayed
```

**TC-NEG-2:** All sections exceed the goal
```
Given a user in Merma detail view
When multiple sections are selected
And all sections exceed the Merma goal percentage
Then all graphs show red lines
```

**TC-NEG-3:** Invalid section selection
```
Given a user in Merma detail view
When the user selects a non-existent section
Then the breakdown is not displayed
```

---

## 5. Integration Test Scenarios

### API Integration Tests

**IT-1:** Quickfilter state synchronization with backend
```
Given a user is in Merma detail view
When the user modifies section quickfilters
Then the state is synchronized with the backend API
And the breakdown view updates with the new data
```

**IT-2:** Product quickfilter state synchronization
```
Given a user is in Merma detail view
When the user modifies product quickfilters
Then the state is synchronized with the backend API
And the breakdown view updates accordingly
```

**IT-3:** Campaign goal data retrieval
```
Given a user is in Merma detail view
When the user accesses the view
Then the campaign goal data is fetched from the API
And the goal dot is displayed if configured
```

---

### Component Integration Tests

**IT-4:** Summary section to Breakdown section navigation
```
Given a user is in the Summary section
When the user navigates to the Breakdown section
Then the breakdown view is rendered correctly
And data is loaded from the API
```

**IT-5:** Breakdown section to Origin section navigation
```
Given a user is in the Breakdown section
When the user navigates to the Origin section
Then the navigation is smooth
And the breakdown state is preserved or reset as required
```

---

### Data Aggregation Integration Tests

**IT-6:** Merma percentage calculation integration
```
Given a backend API returns Merma data for multiple sections
When the frontend calculates Merma percentage
Then the percentage is calculated correctly
And the graph displays the correct value
```

**IT-7:** Goal dot rendering integration
```
Given a backend API returns campaign goal data
When the frontend renders the breakdown graph
Then the goal dot is rendered at the correct position
And the goal value is displayed
```

**IT-8:** Red line rendering for exceeded Merma
```
Given a backend API returns Merma data with exceeded values
When the frontend renders the breakdown graph
Then a red line is displayed for each exceeded section
```

---

### Error Scenario Integration Tests

**IT-9:** Backend API failure handling
```
Given a user is in Merma detail view
When the backend API fails to return data
Then the UI displays an appropriate error message
And no breakdown section is displayed
```

**IT-10:** Invalid quickfilter state handling
```
Given a user is in Merma detail view
When the user submits invalid quickfilter state (e.g., malformed data)
Then the UI displays an error message
And the breakdown view is not rendered
```

**IT-11:** Concurrent quickfilter modifications
```
Given a user is in Merma detail view with breakdown displayed
When the user modifies quickfilters rapidly (multiple changes within seconds)
Then the UI handles concurrent updates gracefully
And the final state reflects the last valid change
```

---

### Performance Integration Tests

**IT-12:** Large dataset performance
```
Given a store with 50+ sections
And a user in Merma detail view
When the user accesses the view
Then the breakdown renders within 3 seconds
```

**IT-13:** Real-time update performance
```
Given a user is in Merma detail view with breakdown displayed
When the user modifies a quickfilter
Then the breakdown updates within 2 seconds
```

---

### User Flow Integration Tests

**IT-14:** Complete workflow - default view
```
Given a user is in the Operations module
When the user navigates to Merma detail view
And no filters are applied
Then the default breakdown by section is displayed
```

**IT-15:** Complete workflow - section selection
```
Given a user is in the Operations module
When the user navigates to Merma detail view
And selects a single section
Then the breakdown by product is displayed
```

**IT-16:** Complete workflow - multiple sections
```
Given a user is in the Operations module
When the user navigates to Merma detail view
And selects multiple sections
Then the breakdown by section is displayed
And each section has its own graph
```

**IT-17:** Complete workflow - section+product selection
```
Given a user is in the Operations module
When the user navigates to Merma detail view
And selects both a section and a product
Then no breakdown section is displayed
```

**IT-18:** Complete workflow - goal configuration
```
Given a store with a configured Merma campaign goal
When a user accesses the Merma detail view
Then the breakdown displays the goal dot on graphs
```

---

### Cross-Component Integration Tests

**IT-19:** Quickfilters to Breakdown data flow
```
Given a user is in Merma detail view
When the user changes quickfilter values
Then the Breakdown section receives the updated data
And the graphs render correctly
```

**IT-20:** Campaign goal configuration to Breakdown display
```
Given a campaign goal is configured in the backend
When a user accesses the Merma detail view
Then the Breakdown section retrieves and displays the goal
```

**IT-21:** Navigation between Summary, Breakdown, and Origin
```
Given a user navigates through Summary → Breakdown → Origin sections
When the user returns to Breakdown from Origin
Then the Breakdown view displays the current quickfilter state
And data is reloaded if needed
```

**IT-22:** Quickfilter persistence across navigation
```
Given a user has selected specific quickfilters
When the user navigates to another section and returns to Merma detail
Then the quickfilters retain their state
And the breakdown displays the saved state
```

---

### UI/UX Integration Tests

**IT-23:** Responsive design on mobile
```
Given a user accesses Merma detail view on a mobile device
When the breakdown is displayed
Then the graphs are responsive and legible
```

**IT-24:** Responsive design on tablet
```
Given a user accesses Merma detail view on a tablet device
When the breakdown is displayed
Then the graphs are responsive and legible
```

**IT-25:** Responsive design on desktop
```
Given a user accesses Merma detail view on a desktop device
When the breakdown is displayed
Then the graphs are responsive and legible
```

**IT-26:** Accessibility - screen reader support for graphs
```
Given a user accesses Merma detail view with screen reader
When the breakdown is displayed
Then graph data is announced via screen reader
```

**IT-27:** Accessibility - color contrast compliance
```
Given a user with visual impairment accesses Merma detail view
When the breakdown is displayed
Then all colors meet accessibility contrast standards
```

---

### Data Consistency Integration Tests

**IT-28:** Section count consistency between Summary and Breakdown
```
Given a user is in Merma detail view
When the user views the Summary section
Then the number of sections matches the number of graphs in Breakdown
```

**IT-29:** Product count consistency between section selection and Breakdown
```
Given a user selects one section in the quickfilters
When the user views the Breakdown section
Then the number of products in the breakdown matches the section's product count
```

**IT-30:** Merma percentage consistency across views
```
Given a user views the Merma detail in Summary section
When the user navigates to the Breakdown section
Then the total Merma percentage matches
```

---

### State Management Integration Tests

**IT-31:** Quickfilter state persistence across page reload
```
Given a user has selected specific quickfilters
When the user reloads the page
Then the quickfilters retain their state
And the breakdown displays the saved state
```

**IT-32:** Breakdown state preservation during navigation
```
Given a user has a breakdown displayed
When the user navigates to another section and returns
Then the breakdown state is preserved
```

**IT-33:** Concurrent user session handling
```
Given two users access the same store Merma data
When both modify quickfilters simultaneously
Then both users see the correct data for their sessions
```

---

### Security Integration Tests

**IT-34:** User permissions for quickfilter modifications
```
Given a user with limited permissions
When the user attempts to modify quickfilters
Then only allowed quickfilters are editable
And unauthorized modifications are rejected
```

**IT-35:** Data access control for breakdown views
```
Given a user with restricted access
When the user accesses Merma detail view
Then the breakdown displays only data the user is authorized to see
```

---

### Data Validation Integration Tests

**IT-36:** Invalid section data handling
```
Given the backend API returns invalid section data
When the frontend processes the data
Then the UI displays an appropriate error
And no breakdown is rendered
```

**IT-37:** Invalid goal data handling
```
Given the backend API returns invalid goal data
When the frontend processes the data
Then the UI displays an appropriate error
And no goal dot is displayed
```

**IT-38:** Null or missing data handling
```
Given the backend API returns null or missing values for sections
When the frontend processes the data
Then the UI displays a fallback value or handles gracefully
```

---

## Summary

This refinement provides:
- Clear, testable acceptance criteria
- Comprehensive edge case analysis
- Structured test strategy
- Detailed functional test scenarios
- Extensive integration test scenarios covering:
  - API integration
  - Component integration
  - Data aggregation
  - Error handling
  - Performance
  - User workflows
  - Cross-component interactions
  - UI/UX responsiveness
  - Data consistency
  - State management
  - Data validation

All tests are in Gherkin syntax and ready for execution.